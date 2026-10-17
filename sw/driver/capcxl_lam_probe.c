/* SPDX-License-Identifier: MIT */
/* CPU-only LAM probe. No PCI, MMIO, DAX or CXL memory is accessed. */
#define _GNU_SOURCE
#include <asm/prctl.h>
#include <cpuid.h>
#include <errno.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>

#ifndef ARCH_GET_UNTAG_MASK
#define ARCH_GET_UNTAG_MASK 0x4001
#define ARCH_ENABLE_TAGGED_ADDR 0x4002
#define ARCH_GET_MAX_TAG_BITS 0x4003
#endif

static int fail(const char *stage)
{
    printf("{\"passed\":false,\"stage\":\"%s\",\"errno\":%d,"
           "\"scope\":\"anonymous_dram_cpu_lam\","
           "\"cxl_transport_measured\":false}\n", stage, errno);
    return 1;
}

/* Explicit machine accesses prevent optimization into untagged C pointers. */
static uint64_t load(uintptr_t address)
{
    uint64_t value;
    __asm__ volatile("movq (%1), %0" : "=r"(value) : "r"(address) : "memory");
    return value;
}

static void store(uintptr_t address, uint64_t value)
{
    __asm__ volatile("movq %1, (%0)" :: "r"(address), "r"(value) : "memory");
}

int main(void)
{
    const uint64_t tag_mask = UINT64_C(63) << 57;
    unsigned long max_bits = 0, untag_mask = 0;
    unsigned int a, b, c, d, pa_bits = 0, va_bits = 0;
    if (__get_cpuid(0x80000008, &a, &b, &c, &d)) {
        pa_bits = a & 0xff;
        va_bits = (a >> 8) & 0xff;
    }
    if (syscall(SYS_arch_prctl, ARCH_GET_MAX_TAG_BITS, &max_bits))
        return fail("get_max_tag_bits");
    if (max_bits < 6) {
        errno = ENOTSUP;
        return fail("six_tag_bits_unavailable");
    }
    if (syscall(SYS_arch_prctl, ARCH_ENABLE_TAGGED_ADDR, 6UL))
        return fail("enable_lam_u57");
    if (syscall(SYS_arch_prctl, ARCH_GET_UNTAG_MASK, &untag_mask))
        return fail("get_untag_mask");
    if (untag_mask != ~tag_mask) {
        errno = EINVAL;
        return fail("unexpected_untag_mask");
    }
    long page_bytes = sysconf(_SC_PAGESIZE);
    if (page_bytes <= 0) {
        errno = EINVAL;
        return fail("page_size");
    }
    void *page = mmap(NULL, (size_t)page_bytes, PROT_READ | PROT_WRITE,
                      MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    if (page == MAP_FAILED)
        return fail("mmap_anonymous");
    uintptr_t raw = (uintptr_t)page;
    unsigned int reads = 0, writes = 0;
    for (unsigned int writer = 0; writer < 64; writer++) {
        uint64_t expected = UINT64_C(0x1234abc000000000) + writer;
        store(raw | ((uint64_t)writer << 57), expected);
        writes++;
        for (unsigned int reader = 0; reader < 64; reader++) {
            if (load(raw | ((uint64_t)reader << 57)) != expected) {
                errno = EIO;
                return fail("cross_tag_alias_readback");
            }
            reads++;
        }
    }
    if (munmap(page, (size_t)page_bytes))
        return fail("munmap");
    printf("{\"passed\":true,\"scope\":\"anonymous_dram_cpu_lam\","
           "\"cxl_transport_measured\":false,\"max_tag_bits\":%lu,"
           "\"untag_mask\":\"0x%016lx\",\"physical_address_bits\":%u,"
           "\"virtual_address_bits\":%u,\"tag_variants\":64,"
           "\"writes\":%u,\"cross_tag_reads\":%u,\"mapping_bytes\":%ld,"
           "\"all_tags_alias_same_storage\":true}\n",
           max_bits, untag_mask, pa_bits, va_bits, writes, reads, page_bytes);
    return 0;
}
