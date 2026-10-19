/* SPDX-License-Identifier: GPL-2.0-only */
/* Destructive sparse native ABI-4 test: 16 reversed physical windows, every
 * page-address bit, payload tail and quarantined page. No raw DAX access.
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>
#include "capcxl_windows_uapi.h"

#define PAYLOAD UINT64_C(33317453824)
#define STRIDE (UINT64_C(1)<<31)
#define RETIRED UINT64_C(0x53fac7000)
static struct capcxl_window grants[16];
static struct page { volatile uint64_t *p; uint64_t backing; unsigned slot; } pages[400];
static unsigned count, live;
static int control = -1;

static void fail(const char *reason)
{
        fprintf(stderr,"WINDOW_MEMORY_FAIL %s errno=%d\n",reason,errno);
        exit(1);
}

static void cleanup(void)
{
        for (unsigned i=0;i<count;i++) munmap((void *)pages[i].p,4096);
        for (unsigned i=0;i<live;i++) {
                if (ioctl(control,CAPCXL_WIN_REVOKE,&grants[i]))
                        fprintf(stderr,"WINDOW_MEMORY_CLEANUP_FAIL slot=%u errno=%d\n",i,errno);
                close(grants[i].fd);
        }
        if (control>=0) close(control);
}

static void add_page(unsigned slot, uint64_t offset)
{
        uint64_t base=grants[slot].backing+offset;
        for (unsigned i=0;i<count;i++) if (pages[i].backing==base) return;
        if (count==400 || offset+4096>grants[slot].bytes) fail("test extent");
        void *p=mmap(NULL,4096,PROT_READ|PROT_WRITE,MAP_SHARED,grants[slot].fd,(off_t)offset);
        if (p==MAP_FAILED) fail("mmap");
        pages[count++]=(struct page){.p=p,.backing=base,.slot=slot};
}

static uint64_t pattern(uint64_t address, unsigned round)
{
        uint64_t v=address^UINT64_C(0xe371bca0d29f8645)^((uint64_t)round<<37);
        v=(v^(v>>30))*UINT64_C(0xbf58476d1ce4e5b9);
        v=(v^(v>>27))*UINT64_C(0x94d049bb133111eb);
        return v^(v>>31);
}

int main(int argc,char **argv)
{
        uint64_t bits=0;
        int found_retired=0;
        setbuf(stdout,NULL); setbuf(stderr,NULL);
        if (argc!=2) { fprintf(stderr,"Usage: %s /dev/capcxl-windows\n",argv[0]); return 2; }
        if (syscall(SYS_arch_prctl,0x4003,&bits) || bits<6 ||
            syscall(SYS_arch_prctl,0x4002,6)) fail("LAM U57 required");
        control=open(argv[1],O_RDWR|O_CLOEXEC);
        if (control<0) fail("open");
        atexit(cleanup);
        for (unsigned i=0;i<16;i++) {
                uint64_t base=(15-i)*STRIDE, extent=PAYLOAD-base;
                if (extent>STRIDE) extent=STRIDE;
                grants[i]=(struct capcxl_window){.backing=base,.bytes=extent,.rights=3};
                if (ioctl(control,CAPCXL_WIN_MINT,&grants[i])) fail("mint");
                live++;
                if (grants[i].slot!=i) fail("expected empty window table");
        }
        for (unsigned i=0;i<16;i++) {
                add_page(i,0); add_page(i,grants[i].bytes-4096);
                for (unsigned b=12;b<31;b++)
                        if ((UINT64_C(1)<<b)+4096<=grants[i].bytes) add_page(i,UINT64_C(1)<<b);
                if (RETIRED>=grants[i].backing && RETIRED+4096<=grants[i].backing+grants[i].bytes) {
                        add_page(i,RETIRED-grants[i].backing); found_retired=1;
                }
        }
        if (!found_retired) fail("retired page coverage");
        printf("WINDOW_MEMORY_BEGIN windows=16 pages=%u payload=%" PRIu64 " reversed_backing=1\n",count,PAYLOAD);
        for (unsigned round=0;round<2;round++) {
                /* Write ALL pages before reading ANY: a truncated PA bit or
                 * bad window translation must not pass a write/read echo. */
                for (unsigned i=0;i<count;i++) {
                        volatile uint64_t *p=(void *)((uintptr_t)pages[i].p|((uint64_t)((i+round)&63)<<57));
                        for (unsigned w=0;w<512;w++) p[w]=pattern(pages[i].backing+w*8,round);
                        __asm__ volatile("mfence" ::: "memory");
                        for (unsigned b=0;b<4096;b+=64) ((volatile uint8_t *)p)[b]^=0xa5;
                }
                __asm__ volatile("mfence" ::: "memory");
                for (unsigned n=0;n<count;n++) {
                        unsigned i=count-1-n;
                        volatile uint64_t *p=(void *)((uintptr_t)pages[i].p|((uint64_t)((63-i-round)&63)<<57));
                        for (unsigned w=0;w<512;w++) {
                                uint64_t expected=pattern(pages[i].backing+w*8,round)^((w%8==0)?0xa5:0);
                                uint64_t actual=p[w];
                                if (actual!=expected) {
                                        fprintf(stderr,"WINDOW_MEMORY_DATA slot=%u backing=%" PRIx64 " expected=%" PRIx64 " actual=%" PRIx64 "\n",
                                                pages[i].slot,pages[i].backing+w*8,expected,actual);
                                        fail("data/alias mismatch");
                                }
                        }
                }
                printf("WINDOW_MEMORY_ROUND_PASS round=%u pages=%u\n",round,count);
        }
        /* Successful acceptance also requires every native revoke to finish. */
        for (unsigned i=0;i<count;i++) if (munmap((void *)pages[i].p,4096)) fail("unmap");
        count=0;
        for (unsigned i=live;i>0;i--) {
                if (ioctl(control,CAPCXL_WIN_REVOKE,&grants[i-1])) fail("revoke");
                close(grants[i-1].fd); live--;
        }
        printf("WINDOW_MEMORY_PASS windows=16 rounds=2 retired_page=1 full_payload_extent=1\n");
        return 0;
}
