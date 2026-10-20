/* SPDX-License-Identifier: GPL-2.0-only */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <linux/reboot.h>
#include <signal.h>
#include <sched.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>
#include "capcxl_windows_uapi.h"

static int checks, device;
static void need(int ok, const char *what)
{
        checks++;
        if (!ok) {
                fprintf(stderr, "WINDOW_DRIVER_FAIL %s errno=%d\n", what, errno);
                if (getpid()==1) usleep(50000); // drain serial before init panic
                exit(1);
        }
}
static uint64_t load(uintptr_t p)
{
        uint64_t v;
        __asm__ volatile("movq (%1), %0" : "=r"(v) : "r"(p) : "memory");
        return v;
}
static void store(uintptr_t p, uint64_t v)
{
        __asm__ volatile("movq %1, (%0); mfence" :: "r"(p), "r"(v) : "memory");
}
static struct capcxl_window mint(uint64_t backing, unsigned rights)
{
        struct capcxl_window g = { .backing=backing, .bytes=4096, .rights=rights };
        need(!ioctl(device, CAPCXL_WIN_MINT, &g), "mint");
        need(g.fd >= 0 && g.generation && (g.key[0] || g.key[1]), "mint result");
        return g;
}
static uintptr_t map_grant(struct capcxl_window *g, int prot)
{
        void *p = mmap(NULL, 4096, prot, MAP_SHARED, g->fd, 0);
        need(p != MAP_FAILED, "map grant");
        return (uintptr_t)p;
}
static void expect_fault(uintptr_t p, int sig)
{
        int status;
        pid_t child=fork(); need(child>=0,"fault fork");
        if (!child) { (void)load(p); _exit(93); }
        need(waitpid(child,&status,0)==child && WIFSIGNALED(status) && WTERMSIG(status)==sig,
             "expected revoked/read-protection fault");
}
static void revoke_grant(struct capcxl_window *g)
{
        need(!ioctl(device, CAPCXL_WIN_REVOKE, g), "revoke");
}
static int run_test(const char *path)
{
        struct capcxl_window g, ro, copy, temp, slots[16];
        uintptr_t p, q, rp;
        int status;
        int model=!strcmp(path,"/dev/capcxl-windows-test");
        int model_timeout=model && getenv("capcxl_model_timeout") &&
                          !strcmp(getenv("capcxl_model_timeout"),"1");
        unsigned deferred_reads=0;
        uint64_t maxbits=0;
        device=open(path,O_RDWR|O_CLOEXEC); need(device>=0,"open control");
        need(!syscall(SYS_arch_prctl,0x4003,&maxbits) && maxbits>=6,"LAM available");
        need(!syscall(SYS_arch_prctl,0x4002,6),"enable LAM U57");
        g=mint(0,3); p=map_grant(&g,PROT_READ|PROT_WRITE);
        for(unsigned tag=0;tag<64;tag++) {
                uintptr_t tagged=p|((uint64_t)tag<<57);
                store(tagged,UINT64_C(0x137593bc12fa0000)+tag);
                for(unsigned r=0;r<64;r++)
                        need(load(p|((uint64_t)r<<57))==UINT64_C(0x137593bc12fa0000)+tag,
                             "LAM tags share mapping; no pointer-tag authority");
        }
        copy=g; need(!ioctl(device,CAPCXL_WIN_IMPORT,&copy),"import copied full key");
        q=map_grant(&copy,PROT_READ|PROT_WRITE);
        need(load(q)==load(p),"import shares object");
        for(unsigned bit=0;bit<128;bit++) {
                temp=g; temp.key[bit/64]^=UINT64_C(1)<<(bit%64);
                errno=0; need(ioctl(device,CAPCXL_WIN_IMPORT,&temp)==-1 && errno==ENOKEY,"full key match");
        }
        ro=mint(0,1); rp=map_grant(&ro,PROT_READ);
        need(load(rp)==load(p),"RO alias shares backing");
        errno=0; need(mmap(NULL,4096,PROT_READ|PROT_WRITE,MAP_SHARED,ro.fd,0)==MAP_FAILED && errno==EACCES,"RO mmap");
        errno=0; need(mprotect((void *)rp,4096,PROT_READ|PROT_WRITE)==-1 && errno==EACCES,"RO mprotect");
        need(mmap(NULL,8192,PROT_READ,MAP_SHARED,g.fd,0)==MAP_FAILED,"mmap extent");
        need(mmap(NULL,4096,PROT_READ,MAP_SHARED,g.fd,4096)==MAP_FAILED,"mmap offset");
        need(mmap(NULL,4096,PROT_READ,MAP_PRIVATE,g.fd,0)==MAP_FAILED,"private alias rejected");
        need(mmap(NULL,4096,PROT_READ|PROT_EXEC,MAP_SHARED,g.fd,0)==MAP_FAILED,"execute rejected");
        // A delegated control fd lets an unprivileged bearer import a grant,
        // but grants no right to mint arbitrary device memory.
        pid_t child=fork(); need(child>=0,"unprivileged fork");
        if (!child) {
                if (setgid(65534) || setuid(65534)) _exit(90);
                temp=g;
                if (ioctl(device,CAPCXL_WIN_MINT,&temp)!=-1 || errno!=EPERM) _exit(91);
                temp=g;
                if (ioctl(device,CAPCXL_WIN_IMPORT,&temp)) _exit(92);
                uintptr_t imported=(uintptr_t)mmap(NULL,4096,PROT_READ,MAP_SHARED,temp.fd,0);
                if ((void *)imported==MAP_FAILED || load(imported)!=load(p)) _exit(93);
                _exit(0);
        }
        need(waitpid(child,&status,0)==child && WIFEXITED(status) && WEXITSTATUS(status)==0,"unprivileged bearer import");
        // Continuously fault/read another grant while management zaps every
        // mapping, fences CPUs, pauses, then resumes. It must preserve data.
        volatile int *stop=mmap(NULL,4096,PROT_READ|PROT_WRITE,MAP_SHARED|MAP_ANONYMOUS,-1,0);
        need(stop!=MAP_FAILED,"shared stop flag"); stop[0]=0; stop[1]=0;
        uint64_t wanted=load(p);
        child=fork(); need(child>=0,"concurrent fork");
        if (!child) {
                while (!stop[0]) {
                        if (load(p)!=wanted || load(q)!=wanted || load(rp)!=wanted) _exit(97);
                        stop[1]++;
                }
                _exit(0);
        }
        while(stop[1]<100) sched_yield();
        for(unsigned i=0;i<32;i++) {
                int before=stop[1];
                temp=mint(4096,3); revoke_grant(&temp); close(temp.fd);
                while(stop[1]==before) sched_yield();
        }
        stop[0]=1;
        need(waitpid(child,&status,0)==child && WIFEXITED(status) && WEXITSTATUS(status)==0,"concurrent zap/refault");
        // The same unique file mapping covers both imports and forked VMAs.
        stop[1]=0;
        child=fork(); need(child>=0,"revocation race fork");
        if (!child) {
                alarm(5);
                for (;;) { if(load(p)!=wanted || load(q)!=wanted) _exit(98); stop[1]++; }
        }
        while(stop[1]<100) sched_yield();
        revoke_grant(&g);
        need(waitpid(child,&status,0)==child && WIFSIGNALED(status) && WTERMSIG(status)==SIGBUS,
             "concurrent revocation faults reader");
        munmap((void *)stop,4096);
        expect_fault(p,SIGBUS); expect_fault(q,SIGBUS);
        errno=0; need(ioctl(device,CAPCXL_WIN_IMPORT,&g)==-1 && errno==ENOKEY,"revoked import");
        errno=0; need(mmap(NULL,4096,PROT_READ,MAP_SHARED,g.fd,0)==MAP_FAILED && errno==EKEYREVOKED,"revoked mmap");
        need(load(rp)==wanted,"separate RO grant survives revoke");
        temp=mint(4096,3);
        need(temp.slot==g.slot && temp.generation>g.generation,"slot generation advance");
        expect_fault(p,SIGBUS); // old PTE/file cannot reach a reused slot
        revoke_grant(&temp); close(temp.fd);
        revoke_grant(&ro); expect_fault(rp,SIGBUS);
        munmap((void *)p,4096); munmap((void *)q,4096); munmap((void *)rp,4096);
        close(g.fd); close(copy.fd); close(ro.fd);
        // Bad output buffers must roll back the minted hardware grant.
        struct capcxl_window *bad=mmap(NULL,4096,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
        need(bad!=MAP_FAILED,"bad-output buffer");
        *bad=(struct capcxl_window){.bytes=4096,.rights=3};
        need(!mprotect(bad,4096,PROT_READ),"protect result buffer");
        errno=0; need(ioctl(device,CAPCXL_WIN_MINT,bad)==-1 && errno==EFAULT,"mint copyout rollback");
        munmap(bad,4096);
        for(unsigned i=0;i<16;i++) slots[i]=mint((uint64_t)i*4096,3);
        temp=(struct capcxl_window){.bytes=4096,.rights=3};
        errno=0; need(ioctl(device,CAPCXL_WIN_MINT,&temp)==-1 && errno==ENOSPC,"slot capacity");
        for(unsigned i=0;i<16;i++) { revoke_grant(&slots[i]); close(slots[i].fd); }
        if (model) {
                // Guest-only management fault: production has no injection
                // parameter. Existing mappings must become unusable and the
                // failed unpublished grant must not leak a module reference.
                g=mint(0,3); p=map_grant(&g,PROT_READ|PROT_WRITE);
                int inject=open("/sys/module/capcxl_windows_test/parameters/test_fail_command",O_WRONLY);
                const char *failure=model_timeout ? "257" : "1";
                size_t failure_bytes=strlen(failure);
                need(inject>=0 && write(inject,failure,failure_bytes)==(ssize_t)failure_bytes,
                     "inject management failure"); close(inject);
                temp=(struct capcxl_window){.backing=4096,.bytes=4096,.rights=3};
                errno=0; need(ioctl(device,CAPCXL_WIN_MINT,&temp)==-1 &&
                             errno==(model_timeout ? ETIMEDOUT : EIO),"management failure propagated");
                expect_fault(p,SIGBUS);
                errno=0; need(ioctl(device,CAPCXL_WIN_IMPORT,&g)==-1 && errno==EIO,"fault closes all admissions");
                munmap((void *)p,4096); close(g.fd);
                FILE *counts=fopen("/sys/module/capcxl_windows_test/parameters/test_deferred_reads","r");
                need(counts && fscanf(counts,"%u",&deferred_reads)==1 && deferred_reads>=400,
                     "asynchronous management completion exercised");
                fclose(counts);
        }
        close(device);
        printf("WINDOW_DRIVER_RESULT {\"passed\":true,\"checks\":%d,\"lam_tags\":64,\"cross_tag_reads\":4096,\"key_bit_flips\":128,\"concurrent_freezes\":64,\"model_deferred_reads\":%u,\"model_command_timeout\":%s,\"trust\":\"kernel_and_PTEs\",\"lam_key_transport\":false}\n",checks,deferred_reads,model_timeout ? "true" : "false");
        return 0;
}
int main(int argc,char **argv)
{
        int pid1=getpid()==1, rc;
        setbuf(stdout,NULL); setbuf(stderr,NULL);
        if (pid1) {
                mkdir("/dev",0755); mkdir("/proc",0755); mkdir("/sys",0755);
                need(!mount("devtmpfs","/dev","devtmpfs",0,NULL),"mount devtmpfs");
                int console=open("/dev/console",O_RDWR);
                if (console>=0) { dup2(console,0); dup2(console,1); dup2(console,2); if(console>2) close(console); }
                need(!mount("proc","/proc","proc",0,NULL),"mount proc");
                need(!mount("sysfs","/sys","sysfs",0,NULL),"mount sysfs");
                int fd=open("/capcxl_windows_test.ko",O_RDONLY);
                need(fd>=0 && !syscall(SYS_finit_module,fd,"",0),"load isolated test module"); close(fd);
        }
        need(pid1 || argc==2,"usage: test_capcxl_windows DEVICE");
        rc=run_test(pid1 ? "/dev/capcxl-windows-test" : argv[1]);
        if (pid1) {
                need(!syscall(SYS_delete_module,"capcxl_windows_test",O_NONBLOCK),"unload: no leaked grant refs");
                printf("WINDOW_DRIVER_GUEST_EXIT %d\n",rc);
                syscall(SYS_reboot,LINUX_REBOOT_MAGIC1,LINUX_REBOOT_MAGIC2,LINUX_REBOOT_CMD_POWER_OFF,NULL);
        }
        return rc;
}
