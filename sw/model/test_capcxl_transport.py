"""Security/lifecycle tests of the proposed host extension (not hardware)."""
from dataclasses import replace
import random
import unittest

from capcxl_transport import (Busy, Denied, Fabric, Grant, LINE, Op, PA_LIMIT,
                              R, Reference, Request, U64, W)

VA, PA = 0x100000, 0x800000
KEY = 0x123456789abcdef00000000000000001


class TransportContract(unittest.TestCase):
    def setUp(self):
        self.f = Fabric(cache_entries=2)
        self.a, self.b = self.f.attach("a"), self.f.attach("b")
        for h in (self.a, self.b):
            h.map(VA, PA, 4 * LINE)
        self.key = self.f.mint(PA, 2 * LINE, key=KEY)
        self.ref = Reference(VA, self.key)

    def test_full_key_survives_translation_and_codec(self):
        request = self.a.request(self.key, self.a.translate(self.ref, 8), Op.READ)
        self.assertEqual(Request.decode(request.encode()), request)
        self.assertEqual(request.key, self.key)
        self.assertEqual(request.address, PA)
        other = replace(request, key=self.key ^ (1 << 127))
        self.assertEqual(other.address, request.address)
        self.assertNotEqual(other.encode(), request.encode())
        with self.assertRaises(Denied):
            self.f.transact(self.a, other)

    def test_native_lam_cannot_distinguish_keys(self):
        # User LAM_U57: bit 56 is zero for these addresses. Masking both
        # pointers produces the same page-walk input; no PA tag appears.
        mask = (1 << 57) - 1
        self.assertEqual((VA | 1 << 57) & mask, (VA | 63 << 57) & mask)

    def test_copied_and_stolen_reference_are_bearers(self):
        self.a.store(self.ref, b"secret!!")
        self.assertEqual(self.b.load(Reference.decode(self.ref.encode())), b"secret!!")
        self.assertEqual(self.b.load(self.ref), b"secret!!")

    def test_reference_encoding_is_24_bytes_and_rejects_truncation(self):
        encoded = self.ref.encode()
        self.assertEqual(len(encoded), 24)
        self.assertEqual(Reference.decode(encoded), self.ref)
        for bad in (encoded[:8], encoded + b"x", encoded[:8] + bytes(16)):
            with self.assertRaises(Denied):
                Reference.decode(bad)

    def test_cross_host_relocation_preserves_key(self):
        c = self.f.attach("c")
        c.map(VA * 2, PA, 2 * LINE)
        self.a.store(self.ref, b"relocate")
        with self.assertRaises(Denied):
            c.load(self.ref)
        self.assertEqual(c.load(Reference(VA * 2, self.key)), b"relocate")

    def test_pointer_advance_and_overflow(self):
        self.assertEqual(self.ref.advance(8), Reference(VA + 8, self.key))
        for ref, delta in ((Reference(U64, KEY), 1), (Reference(0, KEY), -1)):
            with self.assertRaises(Denied):
                ref.advance(delta)

    def test_unknown_key_cannot_read_warm_data(self):
        self.a.store(self.ref, b"secret!!")
        self.assertEqual(self.a.load(self.ref), b"secret!!")
        with self.assertRaises(Denied):
            self.a.load(Reference(VA, KEY + 2))

    def test_rights_checked_on_warm_permission_and_data_hits(self):
        readonly = self.f.mint(PA, LINE, R, KEY + 2)
        ref = Reference(VA, readonly)
        self.a.load(ref)
        with self.assertRaises(Denied):
            self.a.store(ref, b"forged!!")
        self.assertEqual(self.a.load(self.ref), bytes(8))

    def test_write_only_ownership_cannot_expose_old_bytes(self):
        wo = self.f.mint(PA, LINE, W, KEY + 2)
        self.a.store(self.ref, b"secret!!")
        ref = Reference(VA, wo)
        self.b.store(ref.advance(8), b"newbytes")
        with self.assertRaises(Denied):
            self.b.load(ref)
        self.assertEqual(self.a.load(self.ref, 16), b"secret!!newbytes")

    def test_whole_line_bounds_and_last_byte(self):
        self.a.store(self.ref.advance(2 * LINE - 1), b"x")
        self.assertEqual(self.a.load(self.ref.advance(2 * LINE - 1), 1), b"x")
        for off, size in ((2 * LINE, 1), (LINE - 1, 2), (0, 0), (-1, 1)):
            with self.assertRaises(Denied):
                self.a.load(self.ref.advance(off), size)

    def test_non_line_grants_and_invalid_geometry_rejected(self):
        for base, extent, rights in ((PA + 1, LINE, R), (PA, LINE - 1, R),
                                     (PA, 0, R), (PA_LIMIT - LINE, 2 * LINE, R),
                                     (PA, LINE, 0), (PA, LINE, 4)):
            with self.assertRaises(Denied):
                self.f.mint(base, extent, rights)

    def test_untrusted_page_remapping_does_not_extend_grant(self):
        self.b.map(VA * 2, PA + 2 * LINE, LINE)
        with self.assertRaises(Denied):
            self.b.load(Reference(VA * 2, KEY))

    def test_physical_aliases_use_one_coherence_identity(self):
        self.b.map(VA * 2, PA, LINE)
        other = self.f.mint(PA, LINE, R | W, KEY + 2)
        alias = Reference(VA * 2, other)
        self.a.store(self.ref, b"original")
        self.assertEqual(self.b.load(alias), b"original")
        self.b.store(alias, b"modified")
        self.assertEqual(self.a.load(self.ref), b"modified")

    def test_endpoint_cache_collision_compares_complete_key(self):
        self.a.load(self.ref)
        self.assertIsNotNone(self.f.endpoint.cache[KEY % 2])
        # Same index, different full key, same PA, cold requester cache.
        request = self.b.request(KEY + 2, PA, Op.READ)
        with self.assertRaises(Denied):
            self.f.transact(self.b, request)

    def test_permission_cache_hit_avoids_repeated_directory_lookup(self):
        self.a.load(self.ref)
        count = self.f.endpoint.lookups
        for _ in range(50):
            self.a.load(self.ref)
        self.assertEqual(self.f.endpoint.lookups, count)

    def test_writeback_retains_original_full_key(self):
        self.a.store(self.ref, b"dirty!!!")
        self.assertEqual(self.a.cache[PA].dirty_key, KEY)
        self.a.flush_line(PA)
        self.assertEqual(self.f.endpoint.memory[PA], b"dirty!!!" + bytes(56))

    def test_changing_writer_key_drains_old_dirty_authority(self):
        other = self.f.mint(PA, LINE, R | W, KEY + 2)
        self.a.store(self.ref, b"first!!!")
        self.a.store(Reference(VA + 8, other), b"second!!")
        self.assertEqual(self.a.cache[PA].dirty_key, other)
        self.f.revoke(KEY)
        self.assertEqual(self.b.load(Reference(VA, other), 16), b"first!!!second!!")

    def test_revoke_drains_dirty_data_and_revokes_all_copies(self):
        self.a.store(self.ref, b"persist!")
        self.b.load(self.ref)
        self.f.revoke(KEY)
        self.assertEqual(self.f.endpoint.memory[PA][:8], b"persist!")
        self.assertTrue(all(entry is None for entry in self.f.endpoint.cache))
        for host in (self.a, self.b):
            self.assertFalse(host.cache or host.permissions)
            with self.assertRaises(Denied):
                host.load(self.ref)

    def test_revoke_flushes_data_that_never_reached_device(self):
        self.a.store(self.ref, b"pending!")
        self.assertNotIn(PA, self.f.endpoint.memory)
        self.f.revoke(KEY)
        self.assertEqual(self.f.endpoint.memory.get(PA, bytes(LINE))[:8], b"pending!")

    def test_pending_read_prevents_ack_and_does_not_refill_frozen_cache(self):
        reply = self.a.begin_load(self.ref)
        nonce = self.f.begin_revoke(KEY)
        self.f.freeze("a", nonce)
        with self.assertRaises(Busy):
            self.f.acknowledge("a", nonce)
        self.assertEqual(self.a.finish_load(reply), bytes(8))
        self.assertFalse(self.a.cache)
        self.f.acknowledge("a", nonce)
        self.f.freeze("b", nonce)
        self.f.acknowledge("b", nonce)
        self.f.commit_revoke()
        with self.assertRaises(Denied):
            self.a.finish_load(reply)

    def test_late_fill_after_coherent_store_cannot_install_stale_line(self):
        reply = self.a.begin_load(self.ref)
        self.b.store(self.ref, b"newer!!!")
        self.assertEqual(self.a.finish_load(reply), bytes(8))  # read was earlier
        self.assertNotIn(PA, self.a.cache)
        self.assertEqual(self.a.load(self.ref), b"newer!!!")

    def test_missing_ack_and_early_resume_do_not_complete_revocation(self):
        nonce = self.f.begin_revoke(KEY)
        self.f.freeze("a", nonce)
        self.f.acknowledge("a", nonce)
        with self.assertRaises(Busy):
            self.f.commit_revoke()
        with self.assertRaises(Denied):
            self.f.resume("a", nonce)
        self.assertIn(KEY, self.f.endpoint.grants)
        self.assertEqual(self.f.endpoint.epoch, 1)

    def test_stale_duplicate_and_unregistered_ack_rejected(self):
        nonce = self.f.begin_revoke(KEY)
        for name, n in (("a", nonce - 1), ("unknown", nonce)):
            with self.assertRaises(Denied):
                self.f.acknowledge(name, n)
        with self.assertRaises(Busy):
            self.f.acknowledge("a", nonce)
        self.f.freeze("a", nonce)
        self.f.acknowledge("a", nonce)
        with self.assertRaises(Denied):
            self.f.acknowledge("a", nonce)

    def test_frozen_host_cannot_use_warm_cache(self):
        self.a.load(self.ref)
        n = self.f.begin_revoke(KEY)
        self.f.freeze("a", n)
        with self.assertRaises(Busy):
            self.a.load(self.ref)
        with self.assertRaises(Busy):
            self.a.store(self.ref, b"x")

    def test_fence_membership_is_frozen(self):
        self.f.begin_revoke(KEY)
        with self.assertRaises(Busy):
            self.f.attach("new-host")
        with self.assertRaises(Busy):
            self.f.mint(PA, LINE)

    def test_old_epoch_and_domain_rejected_after_commit(self):
        request = self.a.request(KEY, PA, Op.READ)
        self.f.revoke(KEY)
        for q in (request, replace(request, domain=2, epoch=2)):
            with self.assertRaises(Denied):
                self.f.transact(self.a, q)

    def test_old_epoch_rejected_even_for_a_still_live_key(self):
        other = self.f.mint(PA, LINE, key=KEY + 2)
        request = self.a.request(other, PA, Op.READ)
        self.f.revoke(KEY)
        with self.assertRaises(Denied):
            self.f.transact(self.a, request)

    def test_revoked_key_never_reused(self):
        self.f.revoke(KEY)
        with self.assertRaises(Denied):
            self.f.mint(PA, LINE, key=KEY)
        new = self.f.mint(PA, LINE, key=KEY + 2)
        self.a.load(Reference(VA, new))
        with self.assertRaises(Denied):
            self.a.load(self.ref)

    def test_independent_grant_survives_other_key_revocation(self):
        other = self.f.mint(PA, LINE, R, KEY + 2)
        self.f.revoke(KEY)
        self.assertEqual(self.b.load(Reference(VA, other)), bytes(8))

    def test_timeout_is_fail_closed_without_success(self):
        self.a.load(self.ref)
        self.f.begin_revoke(KEY)
        self.f.fail_closed()
        self.assertTrue(self.f.endpoint.closed)
        with self.assertRaises(Busy):
            self.a.load(self.ref)
        with self.assertRaises(Busy):
            self.f.commit_revoke()
        self.assertIn(KEY, self.f.endpoint.grants)

    def test_epoch_wrap_does_not_reactivate_old_authority(self):
        self.f.endpoint.epoch = U64
        with self.assertRaises(Denied):
            self.f.begin_revoke(KEY)
        self.assertTrue(self.f.endpoint.closed)

    def test_transaction_replay_and_sequence_wrap(self):
        request = self.a.request(KEY, PA, Op.READ)
        reply = self.f.transact(self.a, request)
        self.assertEqual(reply.request, request)
        with self.assertRaises(Denied):
            self.f.transact(self.a, request)
        self.a.txn = U64
        with self.assertRaises(Denied):
            self.a.request(KEY, PA, Op.READ)
        self.assertTrue(self.f.endpoint.closed)
        with self.assertRaises(Busy):
            self.b.load(self.ref)

    def test_response_binding_and_duplicate_response(self):
        reply = self.a.begin_load(self.ref)
        with self.assertRaises(Denied):
            self.a.finish_load(replace(reply, request=replace(reply.request, key=KEY + 2)))
        with self.assertRaises(Denied):
            self.a.finish_load(replace(reply, data=b""))
        self.a.finish_load(reply)
        with self.assertRaises(Denied):
            self.a.finish_load(reply)

    def test_request_format_rejects_unknown_and_truncated_packets(self):
        packet = self.a.request(KEY, PA, Op.READ).encode()
        for bad in (packet[:63], packet + b"x", b"FAIL" + packet[4:],
                    packet[:4] + b"\xff" + packet[5:],
                    packet[:5] + b"\x01" + packet[6:],
                    packet[:6] + b"\x08\x00" + packet[8:],
                    packet[:-8] + (1).to_bytes(8, "little")):
            with self.assertRaises(Denied):
                Request.decode(bad)

    def test_request_format_rejects_invalid_fields(self):
        request = self.a.request(KEY, PA, Op.READ)
        for field, value in (("key", 0), ("key", 1 << 128), ("address", PA_LIMIT),
                             ("address", PA + 1), ("epoch", 0), ("txn", 0),
                             ("domain", 0), ("data", b"x")):
            with self.assertRaises(Denied):
                replace(request, **{field: value}).encode()
        write = replace(request, op=Op.WRITEBACK, data=bytes(LINE))
        self.assertEqual(Request.decode(write.encode()), write)

    def test_random_full_access_bounds_against_integer_interval_oracle(self):
        rng = random.Random(20261017)
        for _ in range(10000):
            base = rng.randrange(PA_LIMIT)
            extent = rng.randrange(1, 1024)
            address = base + rng.randrange(-1024, 2048)
            size = rng.randrange(-2, 128)
            rights, right = rng.randrange(1, 4), rng.choice((R, W))
            row = Grant(KEY, base, extent, rights)
            oracle = (size > 0 and base <= address and
                      address + size <= base + extent and bool(rights & right))
            self.assertEqual(row.allows(address, size, right), oracle)

    def test_random_multi_holder_coherence_and_revoke(self):
        # Independent byte-array oracle; mixes holders, grants, cache misses,
        # delayed reads, dirty evictions, and repeated revocation/rotation.
        for seed in (1, 17, 20261017):
            rng = random.Random(seed)
            f = Fabric(cache_entries=2)
            hosts = [f.attach(str(i)) for i in range(3)]
            for host in hosts:
                host.map(VA, PA, 4 * LINE)
            keys = [f.mint(PA, 4 * LINE, key=KEY + 2 * i) for i in range(2)]
            expected = bytearray(4 * LINE)
            for step in range(400):
                host, key = rng.choice(hosts), rng.choice(keys)
                offset = rng.randrange(4 * LINE)
                ref = Reference(VA + offset, key)
                if rng.randrange(3):
                    value = bytes([rng.randrange(256)])
                    host.store(ref, value)
                    expected[offset:offset + 1] = value
                else:
                    self.assertEqual(host.load(ref, 1), bytes(expected[offset:offset + 1]))
                if step and step % 71 == 0:
                    old = keys.pop(0)
                    f.revoke(old)
                    with self.assertRaises(Denied):
                        host.load(Reference(VA, old), 1)
                    keys.append(f.mint(PA, 4 * LINE, key=KEY + 2 * (step + 2)))
                if step % 13 == 0:
                    line = rng.randrange(4) * LINE
                    for h in hosts:
                        h.flush_line(PA + line)
            for line in range(4):
                self.assertEqual(hosts[0].load(Reference(VA + line * LINE, keys[0]), LINE),
                                 bytes(expected[line * LINE:(line + 1) * LINE]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
