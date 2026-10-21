"""Functional/security oracles for the two-CEU architectural contract."""
from dataclasses import replace
import random
import unittest

from capcxl_transport import Busy, Denied, Grant, LINE, Op, PA_LIMIT, R, Reference, W
from capcxl_dual_ceu import DualCEUFabric, EMPTY, Lookup, RECORD, U128, unpack_record

VA, PA = 0x100000, 0x800000


class DualCEUContract(unittest.TestCase):
    def setUp(self):
        # Public deterministic test secret; production key provisioning is absent.
        self.f = DualCEUFabric(cache_entries=2, mint_secret=bytes(range(32)))
        self.a, self.b = self.f.attach('a'), self.f.attach('b')
        for h in (self.a, self.b):
            h.map(VA, PA, 8 * LINE)
        self.key = self.f.mint(PA, 2 * LINE)
        self.ref = Reference(VA, self.key)

    def test_record_is_fixed_per_allocation_not_size_or_host(self):
        for size in (LINE, 4096, 1 << 20, 1 << 35):
            key = self.f.mint(PA + 8 * LINE, size)
            self.assertEqual(len(self.f.endpoint.grants.raw(key)), 64)
        before = self.f.endpoint.metadata()
        self.a.store(self.ref, b'shared!!')
        self.assertEqual(self.b.load(self.ref), b'shared!!')
        self.assertEqual(self.f.endpoint.metadata(), before)
        self.assertEqual(before['active_descriptor_bytes'], 5 * 64)

    def test_metadata_codec_and_reserved_bits(self):
        raw = self.f.endpoint.grants.raw(self.key)
        self.assertEqual(unpack_record(raw), Grant(self.key, PA, 2 * LINE, R | W))
        self.assertEqual(RECORD.size, 64)
        for bad in (raw[:-1], raw + b'x', EMPTY, raw[:56] + bytes([1]) + raw[57:]):
            with self.assertRaises(Denied):
                unpack_record(bad)

    def test_two_independent_ceu_caches_one_authority(self):
        self.a.load(self.ref)
        self.b.load(self.ref)
        x, y = self.f.endpoint.ceus
        self.assertIsNot(x.cache, y.cache)
        self.assertGreater(x.misses, 0)
        self.assertGreater(y.misses, 0)
        self.assertEqual(len(self.f.endpoint.grants), 1)
        self.assertEqual(x.cache[self.key % 2][1], y.cache[self.key % 2][1])

    def test_full_key_collision_does_not_authorize_other_host(self):
        self.b.load(self.ref)
        for bit in range(1, 128):  # preserve the direct-mapped cache index
            request = self.b.request(self.key ^ (1 << bit), PA, Op.READ)
            with self.assertRaises(Denied):
                self.f.transact(self.b, request)

    def test_valid_bearer_copy_including_stolen_copy_is_accepted(self):
        self.a.store(self.ref, b'copy-key')
        self.assertEqual(self.b.load(Reference.decode(self.ref.encode())), b'copy-key')

    def test_os_chosen_translation_cannot_widen_allocation(self):
        self.a.store(self.ref, b'protected')
        self.b.mappings.clear()
        self.b.map(VA, PA + 4 * LINE, LINE)
        with self.assertRaises(Denied):
            self.b.load(self.ref)

    def test_warm_host_cache_does_not_bypass_full_key(self):
        self.a.store(self.ref, b'private!')
        self.b.load(self.ref)
        with self.assertRaises(Denied):
            self.b.load(Reference(VA, self.key ^ (1 << 127)))

    def test_both_ceu_bounds_and_permissions(self):
        ro = self.f.mint(PA + 4 * LINE, LINE, R)
        for h in (self.a, self.b):
            for op, key, address in [(Op.WRITEBACK, ro, PA + 4 * LINE),
                                     (Op.READ, self.key, PA + 2 * LINE),
                                     (Op.READ, self.key, PA - LINE)]:
                req = h.request(key, address, op, bytes(LINE) if op == Op.WRITEBACK else b'')
                with self.assertRaises(Denied):
                    self.f.transact(h, req)

    def test_missing_hardware_ack_blocks_revoke(self):
        nonce = self.f.begin_revoke(self.key)
        self.f.freeze('a', nonce)
        self.f.acknowledge('a', nonce)
        # Host b has no caches/work, but its hardware ACK is still mandatory.
        with self.assertRaises(Busy):
            self.f.commit_revoke()
        self.assertIn(self.key, self.f.endpoint.grants)
        with self.assertRaises(Denied):
            self.f.acknowledge('os-forged-host', nonce)
        with self.assertRaises(Denied):
            self.f.acknowledge('a', nonce)

    def test_dirty_cross_host_data_survives_revocation(self):
        self.a.store(self.ref, b'committed')
        self.assertNotIn(PA, self.f.endpoint.memory)
        self.f.revoke(self.key)
        self.assertEqual(self.f.endpoint.memory[PA][:9], b'committed')
        for h in (self.a, self.b):
            with self.assertRaises(Denied):
                h.load(self.ref)

    def test_both_ceu_caches_invalidated_at_commit(self):
        self.a.load(self.ref)
        self.b.load(self.ref)
        self.f.revoke(self.key)
        self.assertTrue(all(all(row is None for row in c.cache) for c in self.f.endpoint.ceus))
        for h in (self.a, self.b):
            with self.assertRaises(Denied):
                self.f.transact(h, h.request(self.key, PA, Op.READ))

    def test_both_pending_metadata_fills_block_commit(self):
        tickets = [self.f.endpoint.begin_lookup(h.request(self.key, PA, Op.READ), h.name)
                   for h in (self.a, self.b)]
        self.assertTrue(all(isinstance(t, Lookup) for t in tickets))
        nonce = self.f.begin_revoke(self.key)
        for h in ('a', 'b'):
            self.f.freeze(h, nonce)
            self.f.acknowledge(h, nonce)
        with self.assertRaises(Busy):
            self.f.commit_revoke()
        self.f.endpoint.finish_lookup(tickets[0])
        with self.assertRaises(Busy):
            self.f.commit_revoke()
        self.f.endpoint.finish_lookup(tickets[1])
        self.f.commit_revoke()
        for t in tickets:
            with self.assertRaises(Denied):
                self.f.endpoint.finish_lookup(t)

    def test_metadata_completion_cannot_be_substituted(self):
        t = self.f.endpoint.begin_lookup(self.a.request(self.key, PA, Op.READ), 'a')
        with self.assertRaises(Denied):
            self.f.endpoint.finish_lookup(replace(t, request=replace(t.request, key=self.key ^ 1)))
        self.assertIs(self.f.endpoint.ceus[0].pending, t)
        self.f.endpoint.finish_lookup(t)

    def test_pending_cpu_fill_blocks_hardware_ack(self):
        reply = self.b.begin_load(self.ref)
        nonce = self.f.begin_revoke(self.key)
        self.f.freeze('b', nonce)
        with self.assertRaises(Busy):
            self.f.acknowledge('b', nonce)
        self.b.finish_load(reply)
        self.assertFalse(self.b.cache)
        self.f.acknowledge('b', nonce)

    def test_revoked_storage_reused_without_reusing_key(self):
        first = self.key
        for _ in range(128):
            self.f.revoke(self.key)
            self.key = self.f.mint(PA, 2 * LINE)
            self.assertNotEqual(self.key, first)
            self.assertEqual(self.f.endpoint.metadata()['active_descriptor_bytes'], 64)
            self.assertEqual(self.f.endpoint.metadata()['retired_key_records'], 0)
            self.assertEqual(len(self.f.endpoint.grants.slots), 4)
            with self.assertRaises(Denied):
                self.a.load(self.ref)

    def test_counter_exhaustion_never_wraps(self):
        self.a.load(self.ref)
        self.b.load(self.ref)
        self.f.endpoint.serial = U128
        self.f.mint(PA + 4 * LINE, LINE)
        with self.assertRaises(Denied):
            self.f.mint(PA + 5 * LINE, LINE)
        self.assertTrue(self.f.endpoint.closed)
        for h in (self.a, self.b):
            with self.assertRaises((Busy, Denied)):
                h.load(self.ref)

    def test_token_permutation_known_answer(self):
        # FIPS-197 AES-256 vector; test secret only, not entropy validation.
        self.f.endpoint.serial = int('00112233445566778899aabbccddeeff', 16)
        key = self.f.mint(PA, LINE)
        self.assertEqual(key.to_bytes(16, 'little').hex(), '8ea2b7ca516745bfeafc49904b496089')

    def test_no_untrusted_mint_key_or_unregistered_ingress(self):
        with self.assertRaises(Denied):
            self.f.mint(PA, LINE, key=self.key)
        with self.assertRaises(Denied):
            self.f.attach('third')
        with self.assertRaises(Denied):
            self.f.endpoint.authorize(self.a.request(self.key, PA, Op.READ), 'os-spoof')

    def test_replay_is_per_hardware_channel_and_epoch(self):
        request = self.a.request(self.key, PA, Op.READ)
        self.f.transact(self.a, request)
        with self.assertRaises(Denied):
            self.f.transact(self.a, request)
        self.b.load(self.ref)  # its independent transaction sequence is valid
        survivor = self.f.mint(PA + 4 * LINE, LINE)
        old = self.a.request(survivor, PA + 4 * LINE, Op.READ)
        self.f.revoke(self.key)
        with self.assertRaises(Denied):
            self.f.transact(self.a, old)

    def test_independent_bounds_oracle(self):
        rng = random.Random(20261021)
        for n in range(2000):
            h = (self.a, self.b)[n & 1]
            address = PA + rng.randrange(-4, 8) * LINE
            op = rng.choice([Op.READ, Op.WRITEBACK])
            req = h.request(self.key, address, op, bytes(LINE) if op == Op.WRITEBACK else b'')
            allowed = PA <= address and address + LINE <= PA + 2 * LINE
            try:
                self.f.transact(h, req)
                actual = True
            except Denied:
                actual = False
            self.assertEqual(actual, allowed, (n, address, op))

    def test_directory_growth_deletion_and_collision_chains(self):
        rng = random.Random(37)
        live = {self.key: (PA, 2 * LINE)}
        for _ in range(500):
            if len(live) > 1 and rng.randrange(3) == 0:
                key = rng.choice(list(live))
                self.f.revoke(key)
                del live[key]
            else:
                base = PA + rng.randrange(4096) * LINE
                extent = rng.randrange(1, 64) * LINE
                live[self.f.mint(base, extent)] = (base, extent)
            self.assertEqual(set(live), set(self.f.endpoint.grants))
            for key, (base, extent) in live.items():
                self.assertEqual(self.f.endpoint.grants[key], Grant(key, base, extent, R | W))
            usage = self.f.endpoint.metadata()
            self.assertEqual(usage['active_descriptor_bytes'], len(live) * 64)
            self.assertLessEqual(len(live) * 4, usage['directory_slots'] * 3)

    def test_random_two_host_coherence_oracle(self):
        rng = random.Random(73)
        expected = bytearray(2 * LINE)
        for n in range(1000):
            h = rng.choice([self.a, self.b])
            offset = rng.randrange(16) * 8
            ref = Reference(VA + offset, self.key)
            if rng.randrange(2):
                value = rng.getrandbits(64).to_bytes(8, 'little')
                h.store(ref, value)
                expected[offset:offset + 8] = value
            else:
                self.assertEqual(h.load(ref), expected[offset:offset + 8], n)


if __name__ == '__main__':
    unittest.main()
