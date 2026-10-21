"""Explicit object sharing over real in-memory TLS 1.3, with modeled identities.

The certificate authority stands in for hardware attestation/provisioning.
Python contexts and private files are TRUSTED TEST FIXTURES, not OS isolation.
This implements a protocol reference, not a production attestation service.
"""
from datetime import datetime, timedelta, timezone
import hashlib
import json
from pathlib import Path
import secrets
import ssl
import struct
import tempfile

from cryptography import x509
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ed25519
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID

from capcxl_transport import Busy, Denied, LINE, R, Reference, W
from capcxl_dual_ceu import DualCEUFabric


class TLSLab:
    """Provision a lab CA and pinned protected-context identities (not attestation)."""
    def __init__(self):
        self.temp = tempfile.TemporaryDirectory(prefix='capcxl-sharing-')
        self.root = Path(self.temp.name)
        self.now = datetime.now(timezone.utc)
        self.ca_key = ed25519.Ed25519PrivateKey.generate()
        self.ca_name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, 'CapCXL test CA')])
        self.ca = (x509.CertificateBuilder().subject_name(self.ca_name).issuer_name(self.ca_name)
                   .public_key(self.ca_key.public_key()).serial_number(x509.random_serial_number())
                   .not_valid_before(self.now - timedelta(minutes=1))
                   .not_valid_after(self.now + timedelta(days=1))
                   .add_extension(x509.BasicConstraints(ca=True, path_length=0), True)
                   .sign(self.ca_key, None))
        (self.root/'ca.pem').write_bytes(self.ca.public_bytes(serialization.Encoding.PEM))
        self.pins = {}
        self.device = self.identity('device', server=True)

    def identity(self, name, server=False):
        if name in self.pins:
            raise Denied('enrolled identity cannot be silently replaced')
        key = ed25519.Ed25519PrivateKey.generate()
        subject = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, name)])
        builder = (x509.CertificateBuilder().subject_name(subject).issuer_name(self.ca_name)
                   .public_key(key.public_key()).serial_number(x509.random_serial_number())
                   .not_valid_before(self.now - timedelta(minutes=1))
                   .not_valid_after(self.now + timedelta(days=1))
                   .add_extension(x509.BasicConstraints(ca=False, path_length=None), True)
                   .add_extension(x509.ExtendedKeyUsage([
                       ExtendedKeyUsageOID.SERVER_AUTH if server else ExtendedKeyUsageOID.CLIENT_AUTH]), False))
        if server:
            builder = builder.add_extension(x509.SubjectAlternativeName([x509.DNSName('device')]), False)
        cert = builder.sign(self.ca_key, None)
        # Random paths; names are not interpreted as filesystem input.
        stem = secrets.token_hex(12)
        cp, kp = self.root/(stem+'.crt'), self.root/(stem+'.key')
        cp.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
        kp.write_bytes(key.private_bytes(serialization.Encoding.PEM,
                                        serialization.PrivateFormat.PKCS8,
                                        serialization.NoEncryption()))
        kp.chmod(0o600)
        self.pins[name] = hashlib.sha256(cert.public_bytes(serialization.Encoding.DER)).hexdigest()
        return cp, kp

    def channel(self, name):
        identity = self.identity(name)
        client = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        for context, pair in [(client, identity), (server, self.device)]:
            context.minimum_version = context.maximum_version = ssl.TLSVersion.TLSv1_3
            context.verify_mode = ssl.CERT_REQUIRED
            context.load_verify_locations(str(self.root/'ca.pem'))
            context.load_cert_chain(*map(str, pair))
        channel = Channel(client, server)
        if (channel.peer_pin(channel.server) != self.pins[name] or
                channel.peer_pin(channel.client) != self.pins['device']):
            raise Denied('protected-context identity binding failed')
        return channel

    def close(self):
        self.temp.cleanup()


class Channel:
    def __init__(self, client, server):
        self.ci, self.co, self.si, self.so = (ssl.MemoryBIO() for _ in range(4))
        self.client = client.wrap_bio(self.ci, self.co, server_hostname='device')
        self.server = server.wrap_bio(self.si, self.so, server_side=True)
        done = [False, False]
        for _ in range(100):
            for i, peer in enumerate((self.client, self.server)):
                try:
                    peer.do_handshake()
                    done[i] = True
                except ssl.SSLWantReadError:
                    pass
            for src, dst in ((self.co, self.si), (self.so, self.ci)):
                if src.pending:
                    dst.write(src.read())
            if all(done):
                break
        else:
            raise Denied('TLS handshake did not complete')
        assert self.client.version() == self.server.version() == 'TLSv1.3'
        self.wire = []

    @staticmethod
    def peer_pin(peer):
        return hashlib.sha256(peer.getpeercert(binary_form=True)).hexdigest()

    def transfer(self, value, from_host=True, tamper=False):
        raw = json.dumps(value, sort_keys=True, separators=(',', ':')).encode()
        if len(raw) > 4096:
            raise Denied('control frame too large')
        sender, outgoing, incoming, receiver = ((self.client, self.co, self.si, self.server)
            if from_host else (self.server, self.so, self.ci, self.client))
        packet = struct.pack('!I', len(raw)) + raw
        assert sender.write(packet) == len(packet)
        wire = outgoing.read()
        self.wire.append(wire)
        if tamper:
            wire = wire[:-1] + bytes([wire[-1] ^ 1])
        incoming.write(wire)
        length = struct.unpack('!I', receiver.read(4))[0]
        if length > 4096:
            raise Denied('oversized received frame')
        plaintext = b''
        while len(plaintext) < length:
            plaintext += receiver.read(length - len(plaintext))
        return json.loads(plaintext)


class Sharing:
    """Manager-side ALLOC / SHARE / IMPORT. No per-object recipient list.

    Applications execute inside protected host contexts in this model. The OS
    is outside TLS/private-key/handle state. TLS is control traffic only; the
    required keyed CPU/CXL data link remains the architectural Fabric premise.
    """
    def __init__(self, hosts=2, base=0x800000, capacity=1 << 30):
        self.lab = TLSLab()
        self.fabric = DualCEUFabric(max_hosts=hosts)
        self.channels, self.hosts, self.handles, self.seq = {}, {}, {}, {}
        self.base, self.cursor, self.limit = base, base, base + capacity
        for i in range(hosts):
            name = 'host'+str(i)
            self.channels[name] = self.lab.channel(name)
            self.hosts[name] = self.fabric.attach(name)
            self.handles[name], self.seq[name] = {}, 0

    def _request(self, name, op, **fields):
        channel = self.channels[name]
        if channel.peer_pin(channel.server) != self.lab.pins[name]:
            raise Denied('request from wrong protected context')
        request = channel.transfer(dict(version=1, domain=self.fabric.endpoint.domain,
                                         seq=self.seq[name]+1, op=op, **fields))
        if request['domain'] != self.fabric.endpoint.domain or request['seq'] != self.seq[name]+1:
            raise Denied('invalid control session sequence/domain')
        self.seq[name] = request['seq']
        if self.fabric.phase != 'RUN' or self.fabric.endpoint.closed:
            raise Busy('control request during domain fence/failure')
        return request

    def _record(self, key):
        row = self.fabric.endpoint.grants.get(key)
        if row is None:
            raise Denied('unknown/revoked sharing key')
        return dict(key=key, base=row.base, extent=row.extent, rights=row.rights,
                    domain=self.fabric.endpoint.domain, epoch=self.fabric.endpoint.epoch)

    def allocate(self, name, size, rights=R | W):
        req = self._request(name, 'ALLOC', size=size, rights=rights)
        size, rights = req['size'], req['rights']
        if size <= 0 or size % LINE or self.cursor + size > self.limit:
            raise Denied('allocation outside device-owned pool')
        key = self.fabric.mint(self.cursor, size, rights)
        self.cursor += size
        offer = self.channels[name].transfer(dict(kind='OFFER', recipient=name,
                          **self._record(key)), from_host=False)
        return self.import_offer(name, offer)

    def share(self, sender, handle, recipient):
        # The handle and its full key reside in the protected sender context.
        req = self._request(sender, 'SHARE', key=self.handles[sender][handle]['key'],
                            recipient=recipient)
        if req['recipient'] not in self.channels:
            raise Denied('recipient has no enrolled protected channel')
        record = self._record(req['key'])
        recipient = req['recipient']
        ch = self.channels[recipient]
        if ch.peer_pin(ch.server) != self.lab.pins[recipient]:
            raise Denied('recipient channel substitution')
        # Returned object is protected-recipient state, NEVER an OS-visible blob.
        return ch.transfer(dict(kind='OFFER', recipient=recipient, **record), from_host=False)

    def import_offer(self, recipient, offer):
        if offer.get('kind') != 'OFFER' or offer.get('recipient') != recipient:
            raise Denied('offer for another protected recipient')
        req = self._request(recipient, 'IMPORT', key=offer['key'], epoch=offer['epoch'])
        current = self._record(req['key'])
        if req['epoch'] != current['epoch'] or any(offer[k] != v for k, v in current.items()):
            raise Denied('stale or changed object offer; retry sharing')
        confirmed = self.channels[recipient].transfer(dict(kind='IMPORT_OK', **current), from_host=False)
        handle = len(self.handles[recipient]) + 1
        self.handles[recipient][handle] = confirmed
        return handle

    def reference(self, name, handle, virtual):
        # Models a protected hardware key operand, not a userspace pointer API.
        return Reference(virtual, self.handles[name][handle]['key'])

    def close(self):
        self.lab.close()
