"""Executable architectural contract; NOT a native x86/CXL implementation.

The CPU supplies a (cursor, 128-bit key) reference, retains the key across
translation, and authorizes accesses before exposing cached data. The trusted
fabric models coherent physical lines and authenticated, exactly bound replies.
No latency, cryptographic implementation, ISA encoding, or SOF is modeled.
"""
from dataclasses import dataclass
from enum import IntEnum
import secrets
import struct

LINE = 64
PA_LIMIT = 1 << 52
U64 = (1 << 64) - 1
R, W = 1, 2


class Denied(Exception):
    """A completed access fault: no protected data is returned."""


class Busy(Exception):
    """A fence cannot complete yet; it must not report revocation success."""


@dataclass(frozen=True)
class Reference:
    cursor: int
    key: int

    def encode(self):
        if not 0 <= self.cursor <= U64 or not 0 < self.key < 1 << 128:
            raise Denied("invalid reference representation")
        return struct.pack("<Q16s", self.cursor, self.key.to_bytes(16, "little"))

    @classmethod
    def decode(cls, value):
        if len(value) != 24:
            raise Denied("invalid reference size")
        cursor, key = struct.unpack("<Q16s", value)
        reference = cls(cursor, int.from_bytes(key, "little"))
        reference.encode()  # reject the reserved zero key
        return reference

    def advance(self, delta):
        cursor = self.cursor + delta
        if not 0 <= cursor <= U64:
            raise Denied("cursor overflow")
        return Reference(cursor, self.key)


@dataclass(frozen=True)
class Grant:
    key: int
    base: int
    extent: int
    rights: int

    def allows(self, address, size, right):
        return (right in (R, W) and bool(self.rights & right) and
                0 < size <= self.extent and address >= self.base and
                address - self.base <= self.extent - size)


class Op(IntEnum):
    READ = 1
    OWN_WRITE = 2  # read-for-ownership; bytes stay inside the trusted cache
    WRITEBACK = 3
    AUTH_READ = 4
    AUTH_WRITE = 5


@dataclass(frozen=True)
class Request:
    domain: int
    epoch: int
    txn: int
    key: int
    address: int
    op: Op
    data: bytes = b""

    # A test interchange format, NOT a CXL.mem flit or proposed wire cost.
    HEADER = struct.Struct("<4sBBHQQ16sQQQ")

    def validate(self):
        if (not 0 < self.domain <= U64 or not 0 < self.epoch <= U64 or
                not 0 < self.txn <= U64 or not 0 < self.key < 1 << 128 or
                not 0 <= self.address <= PA_LIMIT - LINE or
                self.address % LINE or self.op not in tuple(Op) or
                len(self.data) != (LINE if self.op == Op.WRITEBACK else 0)):
            raise Denied("malformed request")

    def encode(self):
        self.validate()
        return self.HEADER.pack(b"CKT1", self.op, 0, LINE, self.txn,
                                self.epoch, self.key.to_bytes(16, "little"),
                                self.address, self.domain, 0) + self.data

    @classmethod
    def decode(cls, packet):
        if len(packet) < cls.HEADER.size:
            raise Denied("truncated request")
        magic, op, flags, size, txn, epoch, key, address, domain, reserved = (
            cls.HEADER.unpack_from(packet))
        if magic != b"CKT1" or flags or reserved or size != LINE:
            raise Denied("unsupported request format")
        try:
            op = Op(op)
        except ValueError as exc:
            raise Denied("unknown opcode") from exc
        request = cls(domain, epoch, txn, int.from_bytes(key, "little"),
                      address, op, packet[cls.HEADER.size:])
        request.validate()
        return request


@dataclass(frozen=True)
class Reply:
    request: Request
    grant: Grant
    data: bytes
    version: int


@dataclass
class CacheLine:
    data: bytearray
    dirty_key: int = 0


class Endpoint:
    def __init__(self, domain=1, cache_entries=8):
        if not 0 < domain <= U64 or cache_entries < 1:
            raise ValueError("invalid domain or cache size")
        self.domain, self.epoch = domain, 1
        self.grants, self.issued = {}, set()
        self.cache = [None] * cache_entries
        self.memory, self.seen = {}, set()
        self.lookups = 0
        self.closed = False

    def _install(self, base, extent, rights, key=None):
        # Only Fabric's trusted management path calls this, while quiescent.
        if (base < 0 or base % LINE or extent <= 0 or extent % LINE or
                base > PA_LIMIT - extent or rights not in (R, W, R | W)):
            raise Denied("invalid grant geometry/rights")
        if key is None:
            key = secrets.randbits(128)
            while key == 0 or key in self.issued:
                key = secrets.randbits(128)
        if not 0 < key < 1 << 128 or key in self.issued:
            raise Denied("zero, reused, or malformed key")
        self.issued.add(key)
        self.grants[key] = Grant(key, base, extent, rights)
        return key

    def authorize(self, request, channel):
        request.validate()
        if self.closed or request.domain != self.domain or request.epoch != self.epoch:
            raise Denied("closed domain or stale epoch")
        identity = (channel, request.txn)
        if identity in self.seen:
            raise Denied("replayed request")
        self.seen.add(identity)
        slot = request.key % len(self.cache)
        entry = self.cache[slot]
        if entry is None or entry[0] != self.epoch or entry[1].key != request.key:
            self.lookups += 1
            row = self.grants.get(request.key)
            if row is None:
                raise Denied("unknown/revoked key")
            entry = (self.epoch, row)
            self.cache[slot] = entry
        row = entry[1]
        right = R if request.op in (Op.READ, Op.AUTH_READ) else W
        if not row.allows(request.address, LINE, right):
            raise Denied("bounds or rights")
        return row


class Fabric:
    """One coherent domain; global stop/drain/invalidate for every revocation.

    Channel identity routes responses and tracks fence membership. It is NOT
    an authorization principal: endpoint grants contain no host/process ID.
    """
    def __init__(self, domain=1, cache_entries=8):
        self.endpoint = Endpoint(domain, cache_entries)
        self.hosts, self.versions = {}, {}
        self.phase = "RUN"
        self.members, self.acks = frozenset(), set()
        self.nonce, self.target = 0, None

    def attach(self, name):
        if self.phase != "RUN" or name in self.hosts:
            raise Busy("membership is frozen or duplicated")
        host = Host(self, name)
        self.hosts[name] = host
        return host

    def mint(self, base, extent, rights=R | W, key=None):
        # Provisioning-only API: allocation/derivation authorization is an
        # external trusted-manager precondition, not an application RPC.
        if self.phase != "RUN" or any(h.pending for h in self.hosts.values()):
            raise Busy("management is not quiescent")
        return self.endpoint._install(base, extent, rights, key)

    def transact(self, host, request):
        if self.hosts.get(host.name) is not host or host.sealed:
            raise Denied("unregistered or acknowledged channel")
        # Exercise the actual codec on every modeled transport operation.
        request = Request.decode(request.encode())
        row = self.endpoint.authorize(request, host.name)
        address = request.address
        if request.op in (Op.AUTH_READ, Op.AUTH_WRITE):
            return Reply(request, row, b"", self.versions.get(address, 0))
        # Canonical PA coherence. Other keys never create independent aliases.
        for peer in self.hosts.values():
            if peer is host:
                continue
            peer.flush_line(address)
            if request.op in (Op.OWN_WRITE, Op.WRITEBACK):
                peer.cache.pop(address, None)
        if request.op == Op.WRITEBACK:
            self.endpoint.memory[address] = request.data
            self.versions[address] = self.versions.get(address, 0) + 1
            data = b""
        else:
            data = self.endpoint.memory.get(address, bytes(LINE))
        return Reply(request, row, data, self.versions.get(address, 0))

    def begin_revoke(self, key):
        if self.phase != "RUN" or key not in self.endpoint.grants:
            raise Busy("no live grant or previous fence incomplete")
        if self.endpoint.epoch == U64:
            self.fail_closed()
            raise Denied("epoch exhaustion; new domain required")
        self.phase, self.target = "FREEZE", key
        self.nonce = self.endpoint.epoch + 1
        self.members, self.acks = frozenset(self.hosts), set()
        return self.nonce

    def freeze(self, name, nonce):
        if self.phase != "FREEZE" or nonce != self.nonce or name not in self.members:
            raise Denied("stale/unregistered freeze")
        self.hosts[name].frozen = True

    def acknowledge(self, name, nonce):
        if (self.phase != "FREEZE" or nonce != self.nonce or name not in self.members or
                name in self.acks):
            raise Denied("stale/duplicate/unregistered acknowledgment")
        host = self.hosts[name]
        if not host.frozen or host.pending:
            raise Busy("host has not stopped/drained")
        # Trusted hardware action: normal software cannot assert this ACK.
        for address in list(host.cache):
            host.flush_line(address)
        host.cache.clear()
        host.permissions.clear()
        host.sealed = True
        self.acks.add(name)

    def commit_revoke(self):
        if self.phase != "FREEZE" or self.acks != set(self.members):
            raise Busy("missing host fence acknowledgment")
        if any(h.pending or h.cache or h.permissions for h in self.hosts.values()):
            raise Busy("old work or cache state remains")
        # All modeled requests retire synchronously except host pending fills;
        # an implementation must also drain fabric queues/CEU misses/responses.
        self.endpoint.closed = True
        self.endpoint.cache = [None] * len(self.endpoint.cache)
        del self.endpoint.grants[self.target]
        self.endpoint.epoch = self.nonce
        self.phase = "RESUME"
        self.endpoint.closed = False

    def resume(self, name, nonce):
        if self.phase != "RESUME" or nonce != self.nonce or name not in self.acks:
            raise Denied("invalid resume")
        host = self.hosts[name]
        host.epoch, host.frozen, host.sealed = nonce, False, False
        self.acks.remove(name)
        if not self.acks:
            self.phase = "RUN"

    def revoke(self, key):
        nonce = self.begin_revoke(key)
        for name in self.members:
            self.freeze(name, nonce)
        for name in self.members:
            self.acknowledge(name, nonce)
        self.commit_revoke()
        for name in self.members:
            self.resume(name, nonce)
        if not self.members:
            self.phase = "RUN"

    def fail_closed(self):
        self.phase = "FAILED"
        self.endpoint.closed = True
        for host in self.hosts.values():
            host.frozen = True
        # No success/timeout-to-resume shortcut. Unreachable hardware cannot be
        # certified invalidated; recovery requires a new domain and reset fence.


class Host:
    def __init__(self, fabric, name):
        self.fabric, self.name = fabric, name
        self.epoch = fabric.endpoint.epoch
        self.cache, self.permissions, self.pending = {}, {}, {}
        self.txn = 0
        self.frozen = self.sealed = False
        self.mappings = []

    def map(self, virtual, physical, extent):
        if (virtual < 0 or physical < 0 or extent <= 0 or virtual > U64 - extent or
                physical > PA_LIMIT - extent or virtual % LINE or
                physical % LINE or extent % LINE):
            raise Denied("invalid mapping")
        if any(virtual < v + n and v < virtual + extent for v, _, n in self.mappings):
            raise Denied("overlapping mapping")
        self.mappings.append((virtual, physical, extent))

    def translate(self, reference, size):
        # The key is an independent operand, retained across translation.
        # This is the required host extension; it is NOT native LAM behavior.
        if not 0 < reference.key < 1 << 128 or size <= 0:
            raise Denied("invalid reference")
        for virtual, physical, extent in self.mappings:
            offset = reference.cursor - virtual
            if 0 <= offset <= extent - size:
                address = physical + offset
                if address // LINE != (address + size - 1) // LINE:
                    raise Denied("cross-line access must be split before issue")
                return address
        raise Denied("unmapped cursor")

    def check_running(self):
        if self.frozen or self.sealed or self.fabric.phase == "FAILED":
            raise Busy("host domain frozen")
        if self.epoch != self.fabric.endpoint.epoch:
            raise Denied("host epoch stale")

    def request(self, key, address, op, data=b""):
        if self.txn == U64:
            self.fabric.fail_closed()
            raise Denied("transaction sequence exhausted")
        self.txn += 1
        return Request(self.fabric.endpoint.domain, self.epoch, self.txn,
                       key, address, op, data)

    def permission(self, reference, size, right):
        self.check_running()
        address = self.translate(reference, size)
        line = address // LINE * LINE
        identity = (self.fabric.endpoint.domain, self.epoch, reference.key)
        row = self.permissions.get(identity)
        if row is None:
            request = self.request(reference.key, line,
                                   Op.AUTH_READ if right == R else Op.AUTH_WRITE)
            row = self.fabric.transact(self, request).grant
            self.permissions[identity] = row
        # Check each access BEFORE touching data, including warm cache hits.
        if not row.allows(line, LINE, right):
            raise Denied("cached permission denies access")
        return address

    def flush_line(self, address):
        line = self.cache.get(address)
        if line is None or not line.dirty_key:
            return
        request = self.request(line.dirty_key, address, Op.WRITEBACK, bytes(line.data))
        # Clear dirty before the coherent recursion; restore it on failure.
        key, line.dirty_key = line.dirty_key, 0
        try:
            self.fabric.transact(self, request)
        except Exception:
            line.dirty_key = key
            raise

    def begin_load(self, reference, size=8):
        """Force a transport fill, permitting tests to delay its completion."""
        address = self.permission(reference, size, R)
        line = address // LINE * LINE
        self.flush_line(line)
        request = self.request(reference.key, line, Op.READ)
        reply = self.fabric.transact(self, request)
        self.pending[request.txn] = (request, address - line, size)
        return reply

    def finish_load(self, reply):
        pending = self.pending.get(reply.request.txn)
        if pending is None or pending[0] != reply.request:
            raise Denied("unsolicited/replayed/mismatched reply")
        request, offset, size = pending
        if (request.epoch != self.epoch or request.epoch != self.fabric.endpoint.epoch or
                reply.grant.key != request.key or
                not reply.grant.allows(request.address, LINE, R) or len(reply.data) != LINE):
            raise Denied("stale or malformed fill")
        del self.pending[request.txn]
        # A pre-freeze read may retire before the fence ACK. It must not refill
        # a frozen cache. Coherence version changes also forbid stale refill.
        if not self.frozen and reply.version == self.fabric.versions.get(request.address, 0):
            self.cache[request.address] = CacheLine(bytearray(reply.data))
        return reply.data[offset:offset + size]

    def load(self, reference, size=8):
        address = self.permission(reference, size, R)
        line = address // LINE * LINE
        if line not in self.cache:
            return self.finish_load(self.begin_load(reference, size))
        offset = address - line
        return bytes(self.cache[line].data[offset:offset + size])

    def store(self, reference, data):
        address = self.permission(reference, len(data), W)
        line = address // LINE * LINE
        cached = self.cache.get(line)
        if cached and cached.dirty_key and cached.dirty_key != reference.key:
            self.flush_line(line)  # never merge two keys' writeback authority
        # Obtain canonical ownership even when the local data line is warm.
        # Flush our own dirty bytes before the modeled ownership transfer.
        self.flush_line(line)
        request = self.request(reference.key, line, Op.OWN_WRITE)
        reply = self.fabric.transact(self, request)
        cached = CacheLine(bytearray(reply.data), reference.key)
        offset = address - line
        cached.data[offset:offset + len(data)] = data
        self.cache[line] = cached
        self.fabric.versions[line] = self.fabric.versions.get(line, 0) + 1
