// SPDX-License-Identifier: MIT
#include "shm_cap.hpp"
#include <cassert>
#include <cstdio>

struct Record {
    int value;
    explicit Record(int x) : value(x) {}
};

int main()
{
    shm_region_open_opts_t opts{};
    opts.backend = SHM_BACKEND_POSIX;
    opts.flags = SHM_OPEN_CREATE;
    shm_region_t *r = nullptr;
    assert(shm_region_open("/capcxl_cpp", 1 << 20, &opts, &r) == 0);
    shm::ptr<Record> p;
    assert(shm::make<Record>(r, 42, SHM_PERM_DEFAULT, &p, "record",
                            shm::type_tag_of<Record>(), 12345) == 0);
    auto c = shm::cap<Record>::from_ptr(r, p, 42, SHM_PERM_DEFAULT,
                                       SHM_PERM_READ | SHM_PERM_WRITE);
    assert(c && c.valid(r) && c.rw(r)->value == 12345);
    c.rw(r)->value = 6789;
    auto ro = c.narrow(SHM_PERM_READ);
    assert(ro.get(r)->value == 6789 && !ro.rw(r));
    assert(!ro.narrow(SHM_PERM_READ | SHM_PERM_WRITE));
    assert(shm::free(r, p, 42, SHM_PERM_DEFAULT) == 0);
    assert(!c.valid(r) && !c.get(r));
    shm_region_close(r, true);
    std::puts("PASS: C++ construction, typed capability, narrowing and revocation");
}
