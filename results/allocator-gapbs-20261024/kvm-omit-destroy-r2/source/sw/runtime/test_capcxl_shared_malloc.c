/* SPDX-License-Identifier: MIT */
#define _GNU_SOURCE
#include "capcxl_shared_malloc.h"
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <malloc.h>
#include <setjmp.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

#define TAG_MASK (UINT64_C(63)<<57)
enum { OFFER=1,RO,RW,WITHDRAW,DESTROY,DONE };
struct message { int cmd; unsigned seed; struct capcxl_shared_ticket ticket,neighbor; };
static unsigned checks,case_count,alias_checks;
static pid_t worker_pid=-1;
static void cleanup_child(void)
{
    if(worker_pid>0) { kill(worker_pid,SIGKILL);waitpid(worker_pid,NULL,0);worker_pid=-1; }
}
static sigjmp_buf fault_jump;
static volatile sig_atomic_t fault_signal;
static void need(int ok,const char *what)
{
    checks++;
    if(!ok) { dprintf(2,"SHARED_MALLOC_FAIL pid=%d %s errno=%d\n",getpid(),what,errno);exit(1); }
}
static void on_fault(int sig)
{
    if(fault_signal) { fault_signal=sig;siglongjmp(fault_jump,1); }
    _exit(128+sig);
}
static void fault(void *p,int write,int expected)
{
    fault_signal=1;
    if(!sigsetjmp(fault_jump,1)) {
        if(write) *(volatile unsigned char *)p=0x99;
        else { volatile unsigned char x=*(volatile unsigned char *)p;(void)x; }
        __asm__ volatile("mfence" ::: "memory");
        fault_signal=0;need(0,"expected mapping fault");
    }
    need(fault_signal==expected,"correct fault signal");fault_signal=0;
}
static void *small_alloc(size_t size)
{
    int old=capcxl_shared_scope(1);void *p=malloc(size);capcxl_shared_scope(old);
    need(p!=NULL,"shared malloc");return p;
}
static unsigned char pattern(size_t i,unsigned seed) { return (i*37+seed*19)^0x5a; }
static void fill(void *p,size_t bytes,unsigned seed)
{
    volatile unsigned char *v=p;
    for(size_t i=0;i<bytes;i++)v[i]=pattern(i,seed);
    __asm__ volatile("mfence" ::: "memory");
}
static void verify(const void *p,size_t bytes,unsigned seed)
{
    const volatile unsigned char *v=p;
    for(size_t i=0;i<bytes;i++)need(v[i]==pattern(i,seed),"shared bytes");
}
static void send_message(int fd,const struct message *m)
{
    need(send(fd,m,sizeof(*m),MSG_NOSIGNAL)==sizeof(*m),"control send");
}
static struct message receive_message(int fd)
{
    struct message m;need(recv(fd,&m,sizeof(m),MSG_WAITALL)==sizeof(m),"control receive");return m;
}
static void exchange(int fd,struct message m)
{
    send_message(fd,&m);struct message reply=receive_message(fd);
    need(reply.cmd==m.cmd && reply.seed==m.seed,"control reply");
}
static void child(int fd,void *inherited)
{
    checks=0;fault(inherited,0,SIGSEGV);
    need(!setgid(65534) && !setuid(65534),"drop recipient privilege");
    void *p=NULL,*stale=NULL;
    for(;;) {
        struct message m=receive_message(fd);
        if(m.cmd==OFFER) {
            errno=0;need(!capcxl_shared_import(&m.ticket) && errno==EACCES,"same key before grant");
            errno=0;need(!capcxl_shared_import(&m.neighbor) && errno==EACCES,"neighbor is independent");
            if(m.seed==1) for(unsigned bit=0;bit<128;bit++) {
                struct capcxl_shared_ticket wrong=m.ticket;wrong.key[bit/64]^=UINT64_C(1)<<(bit%64);
                errno=0;need(!capcxl_shared_import(&wrong) && errno==ENOKEY,"full import key");
            }
        } else if(m.cmd==RO || m.cmd==RW) {
            p=capcxl_shared_import(&m.ticket);need(p!=NULL,"import shared allocation");
            need(malloc_usable_size(p)==m.ticket.bytes,"exact requested size");
            verify(p,m.ticket.bytes,m.seed);
            errno=0;need(capcxl_shared_grant(p,getppid(),3)==-1 && errno==EPERM,"import cannot delegate");
            if(stale) {
                need(p!=stale,"regrant uses fresh local pointer");fault(stale,0,SIGBUS);
                free(stale);stale=NULL;
            }
            if(m.cmd==RO) fault(p,1,SIGSEGV);
            else fill(p,m.ticket.bytes,m.seed+1);
        } else if(m.cmd==WITHDRAW) {
            fault(p,0,SIGBUS);stale=p;p=NULL;
            errno=0;need(!capcxl_shared_import(&m.ticket) && errno==EACCES,"withdraw prevents reimport");
        } else if(m.cmd==DESTROY) {
            fault(p,0,SIGBUS);free(p);p=NULL;
            errno=0;need(!capcxl_shared_import(&m.ticket) && errno==ENOKEY,"destroy removes object key");
        } else if(m.cmd==DONE) {
            struct capcxl_shared_stats s;need(!capcxl_shared_get_stats(&s) && !s.live_objects,"recipient cleanup");
            need(!capcxl_shared_close(),"recipient close");send_message(fd,&m);close(fd);_exit(0);
        } else need(0,"unknown command");
        send_message(fd,&m);
    }
}
static void abi_tests(void)
{
    need(capcxl_shared_record_bytes()==32,"compact local allocation record");
    capcxl_shared_scope(1);
    void *zero=malloc(0),*zero2=malloc(0);need(zero && zero2 && zero!=zero2,"malloc zero unique");free(zero);free(zero2);
    unsigned char *p=calloc(37,3);need(p!=NULL,"calloc");
    for(unsigned i=0;i<111;i++)need(p[i]==0,"calloc zero");
    fill(p,111,17);void *old=p;p=realloc(p,4097);need(p!=NULL,"realloc grow");verify(p,111,17);fault(old,0,SIGSEGV);
    old=p;p=realloc(p,17);need(p!=NULL,"realloc shrink");verify(p,17,17);fault(old,0,SIGSEGV);free(p);
    for(size_t align=16;align<=8192;align*=2) {
        p=NULL;need(!posix_memalign((void **)&p,align,37) && !((uintptr_t)p&(align-1)),"aligned object");
        fill(p,37,3);verify(p,37,3);free(p);
    }
    p=aligned_alloc(64,128);need(p && !((uintptr_t)p&63),"aligned_alloc");free(p);
    errno=0;need(!aligned_alloc(64,37) && errno==EINVAL,"invalid aligned size");
    errno=0;volatile size_t huge=SIZE_MAX;need(!calloc(huge,2) && errno==ENOMEM,"calloc overflow");
    p=NULL;need(posix_memalign((void **)&p,3,37)==EINVAL && p==NULL,"invalid posix alignment");
    p=valloc(37);need(p && !((uintptr_t)p&4095),"valloc");free(p);
    p=pvalloc(37);need(p && malloc_usable_size(p)==4096,"pvalloc");free(p);
    /* Exercise both address and alignment fields beyond small page offsets. */
    p=NULL;size_t big_align=(size_t)1<<30;
    need(!posix_memalign((void **)&p,big_align,37) &&
         !(((uintptr_t)p & ~TAG_MASK) & (big_align-1)),"large aligned object");
    struct capcxl_shared_ticket aligned;
    need(!capcxl_shared_export(p,&aligned) && aligned.alignment==big_align && aligned.bytes==37,
         "large alignment export");
    fill(p,37,43);verify(p,37,43);free(p);
    /* Full occupancy must fail closed; freeing holes must not alias live data
     * or revive the old VA even when a hardware/backing slot is reused. */
    void *live[16],*retired[8];
    for(unsigned i=0;i<16;i++) { live[i]=malloc(37+i);need(live[i]!=NULL,"fill local slots");fill(live[i],37+i,i+1); }
    errno=0;need(!malloc(1) && errno==ENOSPC,"full local slots reject allocation");
    for(unsigned i=0;i<16;i+=2) { retired[i/2]=live[i];free(live[i]);live[i]=NULL; }
    for(unsigned i=1;i<16;i+=2) verify(live[i],37+i,i+1);
    for(unsigned i=0;i<16;i+=2) {
        live[i]=malloc(37+i);need(live[i] && live[i]!=retired[i/2],"slot reuse fresh VA");
        fault(retired[i/2],0,SIGSEGV);fill(live[i],37+i,i+1);
    }
    for(unsigned i=0;i<16;i++) { verify(live[i],37+i,i+1);free(live[i]); }
    /* More than 63 lifetimes: handles may cycle, VA identities never do. */
    old=NULL;
    for(unsigned i=0;i<80;i++) {
        p=malloc(1);need(p && p!=old,"fresh VA across handle reuse");
        if(old) fault(old,0,SIGSEGV);
        *p=(unsigned char)i;need(*p==(unsigned char)i,"tiny object");old=p;free(p);
    }
    capcxl_shared_scope(0);
}
static int run_test(int argc,char **argv)
{
    if(argc!=3) { dprintf(2,"usage: %s DEVICE off|required\n",argv[0]);return 2; }
    int lam=!strcmp(argv[2],"required");
    if(!lam && strcmp(argv[2],"off")) return 2;
    struct sigaction sa={.sa_handler=on_fault};sigemptyset(&sa.sa_mask);
    need(!sigaction(SIGBUS,&sa,NULL) && !sigaction(SIGSEGV,&sa,NULL),"signal handlers");
    int model=!strcmp(argv[1],"/dev/capcxl-windows-test");
    const char *lock_path=model ? "/tmp/capcxl-malloc-model.lock":"/run/lock/capcxl-0000:3b:00.0.lock";
    const char *inherited_lock=getenv("CAPCXL_MALLOC_LOCK_FD");
    int lock=inherited_lock ? dup(atoi(inherited_lock)):open(lock_path,O_CREAT|O_RDWR|O_CLOEXEC,0600);
    need(lock>=0 && !flock(lock,LOCK_EX|LOCK_NB),"exclusive session");
    need(!capcxl_shared_open(argv[1],lock,0,128*1024,lam),"open shared allocator");
    void *anchor=small_alloc(37);fill(anchor,37,99);
    int sockets[2];need(!socketpair(AF_UNIX,SOCK_SEQPACKET|SOCK_CLOEXEC,0,sockets),"socketpair");
    pid_t worker=fork();need(worker>=0,"two processes");
    if(!worker) { close(sockets[0]);close(lock);child(sockets[1],anchor); }
    worker_pid=worker;atexit(cleanup_child);
    close(sockets[1]);
    static const size_t sizes[]={1,7,16,37,63,64,65,127,256,512,1023,2048,4095,4096,4097,8192};
    for(unsigned i=0;i<sizeof(sizes)/sizeof(sizes[0]);i++) {
        size_t bytes=sizes[i];void *p=small_alloc(bytes);struct message m={.cmd=OFFER,.seed=i+1};
        need(!capcxl_shared_export(p,&m.ticket) && m.ticket.bytes==bytes,"export malloc object");
        need(!capcxl_shared_export(anchor,&m.neighbor),"export neighbor key for denial test");
        need(((uintptr_t)p&TAG_MASK)!=0 || !lam,"tagged malloc pointer");
        fill(p,bytes,m.seed);exchange(sockets[0],m);
        struct capcxl_shared_ticket unused;
        void *wrong=(void *)((uintptr_t)p^(UINT64_C(1)<<57));errno=0;
        need(capcxl_shared_export(wrong,&unused)==-1 && errno==EKEYREJECTED,"local handle substitution denied");
        if(lam) {
            /* Plain native loads prove tags are handles, not access authority. */
            uintptr_t raw=(uintptr_t)p&~TAG_MASK;
            for(unsigned tag=0;tag<64;tag++) {
                uintptr_t address=raw|((uint64_t)tag<<57);unsigned char value;
                __asm__ volatile("movb (%1),%0":"=q"(value):"r"(address):"memory");
                need(value==pattern(0,m.seed),"LAM tags alias authorized window");alias_checks++;
            }
        }
        need(!capcxl_shared_grant(p,worker,1),"grant small object read");m.cmd=RO;exchange(sockets[0],m);
        verify(anchor,37,99);need(!capcxl_shared_withdraw(p,worker),"selective withdrawal");
        m.cmd=WITHDRAW;exchange(sockets[0],m);verify(p,bytes,m.seed);
        need(!capcxl_shared_grant(p,worker,3),"grant small object RW");m.cmd=RW;exchange(sockets[0],m);
        verify(p,bytes,m.seed+1);verify(anchor,37,99);
        free(p);fault(p,0,SIGSEGV);m.cmd=DESTROY;exchange(sockets[0],m);case_count++;
    }
    exchange(sockets[0],(struct message){.cmd=DONE});int status;
    need(waitpid(worker,&status,0)==worker && WIFEXITED(status) && !WEXITSTATUS(status),"recipient exit");
    worker_pid=-1;
    close(sockets[0]);free(anchor);abi_tests();
    struct capcxl_shared_stats stats;need(!capcxl_shared_get_stats(&stats),"stats");
    need(!stats.live_objects && !stats.requested_bytes && !stats.backing_bytes,"no live allocations");
    need(stats.lam_enabled==lam && stats.grants==32 && stats.withdrawals==16,"transport counters");
    need(!capcxl_shared_close(),"close shared allocator");close(lock);
    dprintf(1,"SHARED_MALLOC_RESULT {\"passed\":true,\"model\":%s,\"native_cxl_hardware\":%s,\"lam_enabled\":%s,\"owner_pid\":%d,\"recipient_pid\":%d,\"size_cases\":%u,\"minimum_requested_bytes\":1,\"maximum_requested_bytes\":8192,\"hardware_granule_bytes\":4096,\"local_record_bytes\":32,\"slot_limit_tested\":16,\"grants\":32,\"withdrawals\":16,\"checks\":%u,\"cross_tag_alias_checks\":%u,\"allocations\":%" PRIu64 ",\"key_transport\":\"grant_import_control_path\",\"per_load_tag_transport\":false,\"untrusted_os_enforcement\":false}\n",
        model?"true":"false",model?"false":"true",lam?"true":"false",getpid(),worker,case_count,checks,alias_checks,stats.allocations);
    return 0;
}
int main(int argc,char **argv)
{
    if(getpid()!=1) return run_test(argc,argv);
    mkdir("/proc",0755);mkdir("/sys",0755);mkdir("/dev",0755);mkdir("/tmp",01777);
    need(!mount("proc","/proc","proc",0,NULL) && !mount("sysfs","/sys","sysfs",0,NULL) &&
         !mount("devtmpfs","/dev","devtmpfs",0,NULL),"guest mounts");
    int fd=open("/capcxl_pid_windows_test.ko",O_RDONLY);
    need(fd>=0 && !syscall(SYS_finit_module,fd,"",0),"guest model module");close(fd);
    char *guest[]={"init","/dev/capcxl-windows-test","required",NULL};
    /* Keep PID 1 as a supervisor. A semantic-negative failure must not kill
     * init and interleave a kernel panic with the test's diagnostic oracle. */
    pid_t test=fork();need(test>=0,"guest test process");
    if(!test) exit(run_test(3,guest));
    int status;need(waitpid(test,&status,0)==test,"guest test wait");
    int result=WIFEXITED(status) ? WEXITSTATUS(status):128+WTERMSIG(status);
    if(!result) need(!syscall(SYS_delete_module,"capcxl_pid_windows_test",0),"guest model unload");
    dprintf(1,"SHARED_MALLOC_GUEST_EXIT %d\n",result);sync();reboot(RB_POWER_OFF);return result;
}
