"""Two-CEU architectural model; not host RTL, a CXL wire protocol or hardware evidence.

One protected 64-byte record per allocation. Two independent permission caches
share the directory. Host key storage, pre-cache authorization and authenticated
hardware control channels are TRUSTED MODEL PREMISES, not provided by Linux/LAM.
"""
from collections.abc import Mapping
from dataclasses import dataclass
import hashlib
import secrets
import struct

from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from capcxl_transport import (Busy, Denied, Fabric, Grant, LINE, Op, PA_LIMIT,
                              R, U64, W)

U128 = (1 << 128) - 1
RECORD = struct.Struct('<16sQQ16sIIQ')  # key, base, extent, serial, rights, flags, reserved
EMPTY = bytes(RECORD.size)


def unpack_record(raw):
    if len(raw) != 64:
        raise Denied('malformed allocation record')
    key, base, extent, serial, rights, flags, reserved = RECORD.unpack(raw)
    key, serial = int.from_bytes(key, 'little'), int.from_bytes(serial, 'little')
    if (not key or not serial or flags != 1 or reserved or
            rights not in (R, W, R | W) or extent <= 0 or
            base % LINE or extent % LINE or base > PA_LIMIT - extent):
        raise Denied('invalid allocation record')
    return Grant(key, base, extent, rights)


class Directory(Mapping):
    """Open-addressed protected directory; empty/slack slots are counted too.

    Rehash/growth/deletion are atomic manager actions in this functional model.
    A DDR allocator, rehash FSM and their latency are not implemented here.
    """
    def __init__(self):
        self.slots, self.count = [EMPTY] * 4, 0

    @staticmethod
    def index(key, capacity):
        digest = hashlib.blake2s(key.to_bytes(16, 'little'), digest_size=8).digest()
        return int.from_bytes(digest, 'little') % capacity

    def raw(self, key):
        if not 0 < key <= U128:
            raise KeyError(key)
        slot = self.index(key, len(self.slots))
        for _ in self.slots:
            raw = self.slots[slot]
            if raw == EMPTY:
                raise KeyError(key)
            if int.from_bytes(raw[:16], 'little') == key:
                return raw
            slot = (slot + 1) % len(self.slots)
        raise KeyError(key)

    def __getitem__(self, key):
        return unpack_record(self.raw(key))

    def __len__(self):
        return self.count

    def __iter__(self):
        return (int.from_bytes(raw[:16], 'little') for raw in self.slots if raw != EMPTY)

    def _put(self, raw):
        slot = self.index(int.from_bytes(raw[:16], 'little'), len(self.slots))
        while self.slots[slot] != EMPTY:
            slot = (slot + 1) % len(self.slots)
        self.slots[slot] = raw

    def install(self, raw):
        row = unpack_record(raw)
        if row.key in self:
            raise Denied('duplicate live key')
        if (self.count + 1) * 4 > len(self.slots) * 3:
            old, self.slots = self.slots, [EMPTY] * (2 * len(self.slots))
            for entry in old:
                if entry != EMPTY:
                    self._put(entry)
        self._put(raw)
        self.count += 1

    def __delitem__(self, key):
        self.raw(key)  # validate before changing anything
        remaining = [raw for raw in self.slots if raw != EMPTY and
                     int.from_bytes(raw[:16], 'little') != key]
        capacity = 4
        while len(remaining) * 4 > capacity * 3:
            capacity *= 2
        self.slots, self.count = [EMPTY] * capacity, len(remaining)
        for raw in remaining:
            self._put(raw)


@dataclass(frozen=True)
class Lookup:
    ceu: int
    channel: str
    request: object
    record: bytes


class CEU:
    def __init__(self, entries):
        self.cache = [None] * entries
        self.pending = None
        self.hits = self.misses = 0


class DualEndpoint:
    def __init__(self, domain, cache_entries, mint_secret=None):
        if not 0 < domain <= U64 or cache_entries < 1:
            raise ValueError('invalid domain/cache size')
        self.domain, self.epoch, self.closed = domain, 1, False
        self.grants, self.memory = Directory(), {}
        self.ceus = [CEU(cache_entries), CEU(cache_entries)]
        self.routes, self.last_txn = {}, {}
        self.serial = 1
        self.secret = secrets.token_bytes(32) if mint_secret is None else mint_secret
        if len(self.secret) != 32:
            raise ValueError('AES-256 mint secret must be 32 bytes')

    def _install(self, base, extent, rights, key=None):
        if self.closed:
            raise Denied('domain closed')
        if key is not None:
            raise Denied('caller-selected keys are not a mint interface')
        if (base < 0 or base % LINE or extent <= 0 or extent % LINE or
                base > PA_LIMIT - extent or rights not in (R, W, R | W)):
            raise Denied('invalid allocation geometry/rights')
        # AES is a permutation of distinct 128-bit serials, avoiding a growing
        # retired-key set within one secret/counter lifetime. This is ONE BLOCK
        # opaque-token generation, NOT message encryption or link authentication.
        while True:
            if self.serial > U128:
                self.closed = True
                raise Denied('mint counter exhausted; new protected domain needed')
            serial = self.serial
            self.serial += 1
            cipher = Cipher(algorithms.AES(self.secret), modes.ECB()).encryptor()
            token = cipher.update(serial.to_bytes(16, 'big')) + cipher.finalize()
            key = int.from_bytes(token, 'little')
            if key:
                break
        raw = RECORD.pack(token, base, extent, serial.to_bytes(16, 'little'), rights, 1, 0)
        self.grants.install(raw)
        return key

    def begin_lookup(self, request, channel):
        request.validate()
        if (self.closed or request.domain != self.domain or request.epoch != self.epoch or
                channel not in self.routes):
            raise Denied('closed, stale or unregistered hardware channel')
        c = self.ceus[self.routes[channel]]
        if c.pending is not None:
            raise Busy('CEU metadata fill still pending')
        if request.txn <= self.last_txn.get(channel, 0):
            raise Denied('replayed request')
        self.last_txn[channel] = request.txn
        entry = c.cache[request.key % len(c.cache)]
        if entry is not None and entry[0] == self.epoch and entry[1].key == request.key:
            c.hits += 1
            return self.check(entry[1], request)
        c.misses += 1
        try:
            raw = self.grants.raw(request.key)
        except KeyError:
            raise Denied('unknown or revoked allocation key') from None
        ticket = Lookup(self.routes[channel], channel, request, raw)
        c.pending = ticket
        return ticket

    @staticmethod
    def check(row, request):
        right = R if request.op in (Op.READ, Op.AUTH_READ) else W
        if not row.allows(request.address, LINE, right):
            raise Denied('allocation bounds or rights')
        return row

    def finish_lookup(self, ticket):
        c = self.ceus[ticket.ceu]
        # Only the original trusted completion can retire a pending miss.
        if (c.pending is not ticket or self.closed or
                ticket.request.epoch != self.epoch):
            raise Denied('unsolicited or stale metadata completion')
        row = unpack_record(ticket.record)
        if row.key != ticket.request.key:
            raise Denied('metadata completion key mismatch')
        c.pending = None
        c.cache[row.key % len(c.cache)] = (self.epoch, row)
        return self.check(row, ticket.request)

    def authorize(self, request, channel):
        result = self.begin_lookup(request, channel)
        return self.finish_lookup(result) if isinstance(result, Lookup) else result

    def metadata(self):
        return dict(record_bytes=64, live_allocations=len(self.grants),
                    active_descriptor_bytes=64 * len(self.grants),
                    directory_slots=len(self.grants.slots),
                    directory_bytes_including_empty=64 * len(self.grants.slots),
                    ceu_count=2, entries_per_ceu=len(self.ceus[0].cache),
                    retired_key_records=0,
                    scope='Serialized allocation directory only; excludes CEU/cache/transport/host state')


class DualCEUFabric(Fabric):
    """Two independently cached CEUs, one canonical memory/coherence domain.

    attach/mint/freeze/ack/commit are TRUSTED hardware/manager fixtures. An
    untrusted OS supplies translations, not these methods or key storage.
    """
    def __init__(self, domain=1, cache_entries=8, mint_secret=None, max_hosts=2):
        if max_hosts < 2:
            raise ValueError('at least two host participants required')
        super().__init__(domain, cache_entries)
        self.endpoint = DualEndpoint(domain, cache_entries, mint_secret)
        self.max_hosts = max_hosts

    def attach(self, name):
        if len(self.hosts) == self.max_hosts:
            raise Denied('hardware enrollment capacity exhausted')
        host = super().attach(name)
        self.endpoint.routes[name] = (len(self.hosts) - 1) % 2
        return host

    def mint(self, base, extent, rights=R | W, key=None):
        if any(c.pending is not None for c in self.endpoint.ceus):
            raise Busy('manager cannot relocate metadata during a fill')
        try:
            return super().mint(base, extent, rights, key)
        except Denied:
            if self.endpoint.closed:
                self.fail_closed()  # also stop warm CPU-cache authorization
            raise

    def commit_revoke(self):
        if self.phase != 'FREEZE' or self.acks != set(self.members):
            raise Busy('both enrolled hardware acknowledgments required')
        if any(h.pending or h.cache or h.permissions for h in self.hosts.values()):
            raise Busy('host requests/data/permissions not drained')
        if any(c.pending is not None for c in self.endpoint.ceus):
            raise Busy('CEU metadata lookup not drained')
        self.endpoint.closed = True
        for c in self.endpoint.ceus:
            c.cache = [None] * len(c.cache)
        del self.endpoint.grants[self.target]
        self.endpoint.epoch = self.nonce
        self.phase = 'RESUME'
        self.endpoint.closed = False
