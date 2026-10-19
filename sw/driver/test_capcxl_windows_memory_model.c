/* SPDX-License-Identifier: GPL-2.0-only */
/* Test the sparse userspace oracle, not the driver/FPGA. Linux memfd offsets
 * model window backing. Negative builds deliberately alias physical pages.
 * This binary is only an isolated VM init; never a production module/test.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <unistd.h>
#include "capcxl_windows_uapi.h"

static int model_fd=-1;
static struct { int live, fd; uint64_t base, bytes; } model[16];

static int model_open(const char *name, int flags, ...)
{
        (void)flags;
        if (strcmp(name,"MODEL_ONLY")) { errno=ENODEV; return -1; }
        model_fd=memfd_create("window-memory-oracle",MFD_CLOEXEC);
        if (model_fd<0 || ftruncate(model_fd,INT64_C(34359738368))) return -1;
        return model_fd;
}

static int model_ioctl(int fd, unsigned long command, struct capcxl_window *g)
{
        if (fd!=model_fd) { errno=EBADF; return -1; }
        if (command==CAPCXL_WIN_MINT) {
                for (unsigned i=0;i<16;i++) if (!model[i].live) {
                        int newfd=dup(fd); if(newfd<0) return -1;
                        model[i].live=1; model[i].fd=newfd;
                        model[i].base=g->backing; model[i].bytes=g->bytes;
                        g->slot=i; g->fd=newfd; g->key[0]=i+1; g->key[1]=1; g->generation=1;
                        return 0;
                }
                errno=ENOSPC; return -1;
        }
        if (command==CAPCXL_WIN_REVOKE && g->slot<16 && model[g->slot].live) {
                model[g->slot].live=0; return 0;
        }
        errno=EINVAL; return -1;
}

static void *model_mmap(void *hint, size_t bytes, int prot, int flags, int fd, off_t offset)
{
        for (unsigned i=0;i<16;i++) if (model[i].live && model[i].fd==fd) {
                if (offset<0 || (uint64_t)offset+bytes>model[i].bytes) break;
                uint64_t address=model[i].base+(uint64_t)offset;
#ifdef MODEL_IGNORE_BACKING
                address=offset;
#endif
#ifdef MODEL_DROP_PA_BIT
                address &= ~(UINT64_C(1)<<28);
#endif
                return mmap(hint,bytes,prot,flags,fd,(off_t)address);
        }
        errno=EINVAL; return MAP_FAILED;
}

#define open model_open
#define ioctl model_ioctl
#define mmap model_mmap
#define main sparse_test_main
#include "test_capcxl_windows_memory.c"
#undef main
#undef mmap
#undef ioctl
#undef open

static void end_guest(void)
{
        fflush(NULL); usleep(50000); reboot(RB_POWER_OFF);
}

int main(void)
{
        if (getpid()!=1) return 2;
        mkdir("/dev",0755); mount("devtmpfs","/dev","devtmpfs",0,NULL);
        int console=open("/dev/console",O_RDWR);
        if(console>=0) { dup2(console,0); dup2(console,1); dup2(console,2); }
        setbuf(stdout,NULL); setbuf(stderr,NULL); atexit(end_guest);
        puts("WINDOW_MEMORY_ORACLE_MODEL_ONLY no_driver_no_CXL_no_FPGA");
        char *argv[]={"oracle-init","MODEL_ONLY",NULL};
        int rc=sparse_test_main(2,argv);
        puts("WINDOW_MEMORY_ORACLE_MODEL_PASS");
        return rc;
}
