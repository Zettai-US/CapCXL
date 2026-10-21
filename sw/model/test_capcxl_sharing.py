"""Real TLS control exchange; host protection/attestation and CXL remain modeled."""
import ssl
import unittest
from capcxl_transport import Busy, Denied, LINE, Op, Reference
from capcxl_sharing import Sharing

VA = 0x100000


class ObjectSharing(unittest.TestCase):
    def setUp(self):
        self.s = Sharing(hosts=4)
        self.addCleanup(self.s.close)
        self.a = self.s.allocate('host0', 4 * LINE)
        self.key = self.s.handles['host0'][self.a]['key']
        self.base = self.s.handles['host0'][self.a]['base']
        for i, host in enumerate(self.s.hosts.values()):
            host.map(VA + i * 4096, self.base, 4 * LINE)

    def test_tls13_mutual_identity_and_ciphertext_only_relay(self):
        for name, channel in self.s.channels.items():
            self.assertEqual(channel.client.version(), 'TLSv1.3')
            self.assertEqual(channel.server.version(), 'TLSv1.3')
            self.assertEqual(channel.peer_pin(channel.server), self.s.lab.pins[name])
            self.assertEqual(channel.peer_pin(channel.client), self.s.lab.pins['device'])
            for record in channel.wire:
                self.assertNotIn(str(self.key).encode(), record)
                self.assertNotIn(self.key.to_bytes(16, 'little'), record)

    def test_explicit_two_host_offer_import_and_shared_data(self):
        before = self.s.fabric.endpoint.metadata()
        a = self.s.reference('host0', self.a, VA)
        self.s.hosts['host0'].store(a, b'shared!!')
        self.assertFalse(self.s.handles['host1'])
        offer = self.s.share('host0', self.a, 'host1')
        self.assertFalse(self.s.handles['host1'])  # SHARE is not IMPORT
        b = self.s.import_offer('host1', offer)
        ref = self.s.reference('host1', b, VA + 4096)
        self.assertEqual(self.s.hosts['host1'].load(ref), b'shared!!')
        self.assertEqual(a.key, ref.key)
        self.assertEqual(self.s.fabric.endpoint.metadata(), before)
        self.assertEqual(self.s.fabric.endpoint.routes['host0'], 0)
        self.assertEqual(self.s.fabric.endpoint.routes['host1'], 1)

    def test_four_hosts_transitive_share_one_object_record(self):
        handles = [self.a]
        for i in range(1, 4):
            offer = self.s.share('host'+str(i-1), handles[-1], 'host'+str(i))
            handles.append(self.s.import_offer('host'+str(i), offer))
        before = self.s.fabric.endpoint.metadata()
        refs = [self.s.reference('host'+str(i), handles[i], VA + i * 4096) for i in range(4)]
        for i in range(4):
            value = (i + 100).to_bytes(8, 'little')
            self.s.hosts['host'+str(i)].store(refs[i], value)
            for j in range(4):
                self.assertEqual(self.s.hosts['host'+str(j)].load(refs[j]), value)
        self.assertEqual(before['live_allocations'], 1)
        self.assertEqual(before['active_descriptor_bytes'], 64)
        self.assertEqual(self.s.fabric.endpoint.metadata(), before)
        self.assertEqual(list(self.s.fabric.endpoint.routes.values()), [0, 1, 0, 1])

    def test_shared_keys_do_not_require_sender_identity_for_access(self):
        offer = self.s.share('host0', self.a, 'host3')
        handle = self.s.import_offer('host3', offer)
        ref = self.s.reference('host3', handle, VA + 3 * 4096)
        self.assertEqual(self.s.hosts['host3'].load(ref), bytes(8))
        self.assertEqual(ref.key, self.key)

    def test_os_ciphertext_tampering_is_rejected(self):
        with self.assertRaises(ssl.SSLError):
            self.s.channels['host1'].transfer({'op':'IMPORT','key':self.key}, tamper=True)
        self.assertFalse(self.s.handles['host1'])

    def test_os_ciphertext_cannot_be_redirected_to_another_tls_session(self):
        a, b = self.s.channels['host1'], self.s.channels['host2']
        a.transfer({'op':'SHARE','key':self.key})
        b.si.write(a.wire[-1])
        with self.assertRaises(ssl.SSLError):
            b.server.read(4)
        self.assertFalse(self.s.handles['host2'])

    def test_tls_record_replay_is_rejected(self):
        channel = self.s.channels['host1']
        channel.transfer({'op':'IMPORT','key':self.key})
        channel.si.write(channel.wire[-1])
        with self.assertRaises(ssl.SSLError):
            channel.server.read(4)

    def test_recipient_identity_substitution_is_rejected(self):
        self.s.channels['host1'] = self.s.channels['host2']
        with self.assertRaises(Denied):
            self.s.share('host0', self.a, 'host1')

    def test_unenrolled_recipient_and_identity_replacement_rejected(self):
        with self.assertRaises(Denied):
            self.s.share('host0', self.a, 'host99')
        with self.assertRaises(Denied):
            self.s.lab.identity('host1')

    def test_offer_is_bound_to_recipient_and_metadata(self):
        offer = self.s.share('host0', self.a, 'host1')
        with self.assertRaises(Denied):
            self.s.import_offer('host2', offer)
        forged = dict(offer, extent=offer['extent']*2)
        with self.assertRaises(Denied):
            self.s.import_offer('host1', forged)

    def test_revoke_between_share_and_import_rejected(self):
        offer = self.s.share('host0', self.a, 'host1')
        self.s.fabric.revoke(self.key)
        with self.assertRaises(Denied):
            self.s.import_offer('host1', offer)
        with self.assertRaises(Denied):
            self.s.share('host0', self.a, 'host2')

    def test_sharing_during_freeze_rejected(self):
        self.s.fabric.begin_revoke(self.key)
        with self.assertRaises(Busy):
            self.s.share('host0', self.a, 'host1')

    def test_four_host_revocation_waits_for_last_hardware_ack(self):
        handles = {'host0':self.a}
        for i in range(1,4):
            name = 'host'+str(i)
            handles[name] = self.s.import_offer(name, self.s.share('host0', self.a, name))
        for i, name in enumerate(handles):
            self.s.hosts[name].load(self.s.reference(name, handles[name], VA+i*4096))
        nonce = self.s.fabric.begin_revoke(self.key)
        for i in range(3):
            name = 'host'+str(i)
            self.s.fabric.freeze(name, nonce)
            self.s.fabric.acknowledge(name, nonce)
        with self.assertRaises(Busy):
            self.s.fabric.commit_revoke()
        self.s.fabric.freeze('host3', nonce)
        self.s.fabric.acknowledge('host3', nonce)
        self.s.fabric.commit_revoke()
        for name in handles:
            self.s.fabric.resume(name, nonce)
        for i, name in enumerate(handles):
            with self.assertRaises(Denied):
                self.s.hosts[name].load(self.s.reference(name, handles[name], VA+i*4096))

    def test_unshared_host_cannot_guess_key_at_same_address(self):
        self.s.hosts['host0'].store(self.s.reference('host0', self.a, VA), b'private!')
        with self.assertRaises(Denied):
            self.s.hosts['host1'].load(Reference(VA + 4096, self.key ^ (1 << 127)))


if __name__ == '__main__':
    unittest.main()
