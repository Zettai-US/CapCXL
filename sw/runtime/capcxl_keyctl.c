/* SPDX-License-Identifier: MIT */
#include "capcxl_runtime.h"

#include <stdio.h>
#include <string.h>

static void print_stats(void)
{
    capcxl_runtime_stats_t s;

    if (__capcxl_runtime_stats(&s) != 0) {
        fprintf(stderr, "failed to read CapCXL runtime stats\n");
        return;
    }

    printf("initialized=%d hw=%d lam=%d amx=%d active_regions=%u shadow_slots=%u\n",
           s.initialized, s.hw_enabled, s.lam_enabled, s.amx_enabled,
           s.active_regions, s.shadow_slots);
    printf("ceu_status=0x%016llx fault_info=0x%016llx\n",
           (unsigned long long)s.ceu_status,
           (unsigned long long)s.fault_info);
}

int main(int argc, char **argv)
{
    if (__capcxl_runtime_init() != 0) {
        fprintf(stderr, "CapCXL runtime initialization failed\n");
        return 1;
    }

    if (argc > 1 && strcmp(argv[1], "amx") == 0) {
        return __capcxl_runtime_enable_amx() == 0 ? 0 : 1;
    }

    print_stats();
    return 0;
}
