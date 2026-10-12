/* SPDX-License-Identifier: MIT */
/* Link-time test adapter. Assertions and allocator operations are unchanged.
 * All upstream tests use one region at a time; a DAX run is exclusive and
 * destructive to the selected test device's allocator region.
 */
#include "shm_alloc.h"
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>

int __real_shm_region_open(const char *, size_t,
                          const shm_region_open_opts_t *, shm_region_t **);
int __real_shm_unlink(const char *);

static const char *test_name(const char *name, char *buf, size_t n)
{
    const char *prefix = getenv("CAPCXL_TEST_PREFIX");
    if (!prefix || !*prefix) return name;
    if (snprintf(buf, n, "/%s_%s", prefix, name[0] == '/' ? name + 1 : name) >= (int)n)
        return NULL;
    return buf;
}

int __wrap_shm_region_open(const char *name, size_t bytes,
                          const shm_region_open_opts_t *opts, shm_region_t **out)
{
    const char *dax = getenv("CAPCXL_TEST_DAX");
    shm_region_open_opts_t copy = opts ? *opts : (shm_region_open_opts_t){0};
    char buf[256];
    if (dax && *dax) {
        copy.backend = SHM_BACKEND_DAX;
        name = dax;
    } else {
        name = test_name(name, buf, sizeof(buf));
        if (!name) return ENAMETOOLONG;
    }
    int rc = __real_shm_region_open(name, bytes, &copy, out);
    fprintf(stderr, "BACKEND_OPEN backend=%s path=%s logical_bytes=%zu rc=%d\n",
            copy.backend == SHM_BACKEND_DAX ? "dax" : "posix", name, bytes, rc);
    return rc;
}

int __wrap_shm_unlink(const char *name)
{
    const char *dax = getenv("CAPCXL_TEST_DAX");
    char buf[256];
    if (dax && *dax) return 0; /* Creating the next region initializes it. */
    name = test_name(name, buf, sizeof(buf));
    if (!name) { errno = ENAMETOOLONG; return -1; }
    return __real_shm_unlink(name);
}
