/* SPDX-License-Identifier: GPL-2.0-only */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <setjmp.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>
#include "capcxl_pid_windows_uapi.h"

enum { DENIED=1, IMPORT_RO, CHECK, WITHDRAWN, IMPORT_RW, ROUNDTRIP, DESTROYED };
struct message { int command, checks; uint64_t nonce; };
static int control=-1, checks, owner_live;
static pid_t owner_pid, worker=-1;
static struct capcxl_pid_window object;
static sigjmp_buf fault_jump;
static volatile sig_atomic_t expected_signal;
static void need(int ok, const char *what)
{
        checks++;
        if (!ok) { fprintf(stderr,"PID_WINDOWS_FAIL pid=%d %s errno=%d\n",getpid(),what,errno);exit(1); }
}
static void cleanup(void)
{
        if (getpid()!=owner_pid) return;
        if (worker>0) { kill(worker,SIGKILL);waitpid(worker,NULL,0);worker=-1; }
        if (owner_live) { (void)ioctl(control,CAPCXL_PID_DESTROY,&object);owner_live=0; }
}
static void signal_handler(int sig)
{
        if (expected_signal) { expected_signal=sig;siglongjmp(fault_jump,1); }
        _exit(100+sig);
}
static void fault_at(volatile uint64_t *p, int write, int signal)
{
        expected_signal=1;
        if (!sigsetjmp(fault_jump,1)) {
                if (write) *p=UINT64_C(0xbad0bad0);
                else { volatile uint64_t value=*p;(void)value; }
                __asm__ volatile("mfence" ::: "memory");
                expected_signal=0;need(0,"expected access fault");
        }
        need(expected_signal==signal,"correct access signal");expected_signal=0;
}
static uint64_t word(uint64_t nonce, size_t index)
{
        return (UINT64_C(0x9e3779b97f4a7c15)*(index+1))^nonce;
}
static void fill(volatile uint64_t *p,uint64_t nonce)
{
        for(size_t i=0;i<object.bytes/8;i++)p[i]=word(nonce,i);
        __asm__ volatile("mfence" ::: "memory");
}
static void verify(volatile uint64_t *p,uint64_t nonce)
{
        for(size_t i=0;i<object.bytes/8;i++)need(p[i]==word(nonce,i),"shared CXL bytes");
}
static void transmit(int sock,struct message m)
{
        need(send(sock,&m,sizeof(m),MSG_NOSIGNAL)==sizeof(m),"send control message");
}
static struct message receive(int sock)
{
        struct message m;
        need(recv(sock,&m,sizeof(m),MSG_WAITALL)==sizeof(m),"receive control message");return m;
}
static int exchange(int sock,int command,uint64_t nonce)
{
        struct message r;
        transmit(sock,(struct message){.command=command,.nonce=nonce});r=receive(sock);
        need(r.command==command && r.nonce==nonce,"response ownership");return r.checks;
}
static void worker_main(int sock,volatile uint64_t *inherited)
{
        struct capcxl_pid_window g={.fd=-1},old={.fd=-1},u;
        volatile uint64_t *p=NULL,*stale=NULL;
        int last_checks=0;
        // A fork cannot inherit a populated PFN mapping or map the parent's fd.
        fault_at(inherited,0,SIGSEGV);
        errno=0;
        need(mmap(NULL,object.bytes,PROT_READ,MAP_SHARED,object.fd,0)==MAP_FAILED && errno==EACCES,
             "inherited owner fd denied");
        close(object.fd);object.fd=-1;
        need(!setgid(65534) && !setuid(65534),"drop child privilege");
        for(;;) {
                struct message m=receive(sock);
                if(m.command==DENIED) {
                        u=object;errno=0;
                        need(ioctl(control,CAPCXL_PID_IMPORT,&u)==-1 && errno==EACCES,"same key before grant denied");
                        u=object;u.target_pid=getpid();errno=0;
                        need(ioctl(control,CAPCXL_PID_GRANT,&u)==-1 && errno==EPERM,"self grant denied");
                        need(ioctl(control,CAPCXL_PID_DESTROY,&u)==-1 && errno==EPERM,"nonowner destroy denied");
                        u=object;u.target_pid=0;
                        need(ioctl(control,CAPCXL_PID_MINT,&u)==-1 && errno==EPERM,"unprivileged mint denied");
                        for(unsigned bit=0;bit<128;bit++) {
                                u=object;u.key[bit/64]^=UINT64_C(1)<<(bit%64);errno=0;
                                need(ioctl(control,CAPCXL_PID_IMPORT,&u)==-1 && errno==ENOKEY,"all key bits checked");
                        }
                } else if(m.command==IMPORT_RO || m.command==IMPORT_RW) {
                        u=object;
                        need(!ioctl(control,CAPCXL_PID_IMPORT,&u),"PID import");
                        need(u.key[0]==object.key[0] && u.key[1]==object.key[1] &&
                             u.target_pid==getpid() && u.slot!=object.slot &&
                             u.flags==(CAPCXL_PID_BOUND|CAPCXL_PID_UC_WINDOW),"shared key, distinct PID/window");
                        need(u.rights==(m.command==IMPORT_RO ? 1U : 3U),"granted rights");
                        if(old.fd>=0) {
                                need(u.generation>old.generation && u.slot==old.slot,"slot generation advances");
                                fault_at(stale,0,SIGBUS);
                                errno=0;
                                need(mmap(NULL,4096,PROT_READ,MAP_SHARED,old.fd,0)==MAP_FAILED && errno==EKEYREVOKED,
                                     "old fd remains revoked after regrant");
                                munmap((void *)stale,object.bytes);close(old.fd);old.fd=-1;stale=NULL;
                        }
                        g=u;
                        p=mmap(NULL,g.bytes,PROT_READ|(g.rights&2 ? PROT_WRITE : 0),MAP_SHARED,g.fd,0);
                        need(p!=MAP_FAILED,"map PID window");verify(p,m.nonce);
                        errno=0;
                        need(mmap(NULL,4096,PROT_READ,MAP_SHARED,g.fd,g.bytes)==MAP_FAILED && errno==EINVAL,"mapping bounds");
                        if(m.command==IMPORT_RO) {
                                errno=0;
                                need(mmap(NULL,g.bytes,PROT_READ|PROT_WRITE,MAP_SHARED,g.fd,0)==MAP_FAILED && errno==EACCES,
                                     "RO writable mmap denied");
                                errno=0;
                                need(mprotect((void *)p,g.bytes,PROT_READ|PROT_WRITE)==-1 && errno==EACCES,"RO mprotect denied");
                                fault_at(p,1,SIGSEGV);verify(p,m.nonce);
                        } else fill(p,m.nonce+1);
                } else if(m.command==CHECK) verify(p,m.nonce);
                else if(m.command==ROUNDTRIP) { verify(p,m.nonce);fill(p,m.nonce+1); }
                else if(m.command==WITHDRAWN || m.command==DESTROYED) {
                        fault_at(p,0,SIGBUS);
                        u=object;errno=0;
                        need(ioctl(control,CAPCXL_PID_IMPORT,&u)==-1 &&
                             errno==(m.command==WITHDRAWN ? EACCES : ENOKEY),"post revoke import denied");
                        errno=0;
                        need(mmap(NULL,4096,PROT_READ,MAP_SHARED,g.fd,0)==MAP_FAILED && errno==EKEYREVOKED,
                             "revoked fd mapping denied");
                        if(m.command==WITHDRAWN) { old=g;stale=p;g.fd=-1;p=NULL; }
                        else { munmap((void *)p,object.bytes);close(g.fd);g.fd=-1;p=NULL; }
                } else need(0,"unknown child command");
                m.checks=checks-last_checks;last_checks=checks;transmit(sock,m);
                if(m.command==DESTROYED) { close(sock);close(control);_exit(0); }
        }
}
int main(int argc,char **argv)
{
        volatile uint64_t *p;
        struct capcxl_pid_window u;
        int socks[2],status,child_checks=0,model;
        uint64_t nonce=UINT64_C(0x1234fedc56ab0000);
        struct sigaction sa={.sa_handler=signal_handler};
        if(argc!=2) { fprintf(stderr,"usage: %s /dev/capcxl-windows[-test]\n",argv[0]);return 2; }
        setvbuf(stdout,NULL,_IOLBF,0);setvbuf(stderr,NULL,_IOLBF,0);
        owner_pid=getpid();atexit(cleanup);
        sigemptyset(&sa.sa_mask);need(!sigaction(SIGBUS,&sa,NULL) && !sigaction(SIGSEGV,&sa,NULL),"fault handlers");
        model=!strcmp(argv[1],"/dev/capcxl-windows-test");
        control=open(argv[1],O_RDWR|O_CLOEXEC);need(control>=0,"open control");
        object=(struct capcxl_pid_window){.bytes=65536,.rights=3,.fd=-1};
        need(!ioctl(control,CAPCXL_PID_MINT,&object),"owner allocation");owner_live=1;
        need(object.target_pid==owner_pid && object.fd>=0 && object.generation,"owner identity");
        p=mmap(NULL,object.bytes,PROT_READ|PROT_WRITE,MAP_SHARED,object.fd,0);
        need(p!=MAP_FAILED,"owner mapping");fill(p,nonce);verify(p,nonce);
        need(!socketpair(AF_UNIX,SOCK_SEQPACKET|SOCK_CLOEXEC,0,socks),"control socketpair");
        worker=fork();need(worker>=0,"second Linux process");
        if(!worker) { close(socks[0]);worker_main(socks[1],p); }
        close(socks[1]);
        printf("PID_WINDOWS_PROCESSES owner=%d recipient=%d bytes=%" PRIu64 " model=%d\n",owner_pid,worker,(uint64_t)object.bytes,model);
        child_checks+=exchange(socks[0],DENIED,nonce);
        u=object;u.target_pid=worker;u.rights=1;
        need(!ioctl(control,CAPCXL_PID_GRANT,&u),"owner grants read-only");
        need(u.fd==-1 && u.target_pid==worker && u.slot!=object.slot && u.rights==1,"grant descriptor");
        child_checks+=exchange(socks[0],IMPORT_RO,nonce);
        nonce++;fill(p,nonce);child_checks+=exchange(socks[0],CHECK,nonce);
        u=object;u.target_pid=worker;
        need(!ioctl(control,CAPCXL_PID_WITHDRAW,&u),"withdraw recipient");
        verify(p,nonce);child_checks+=exchange(socks[0],WITHDRAWN,nonce);
        u=object;u.target_pid=worker;u.rights=3;
        need(!ioctl(control,CAPCXL_PID_GRANT,&u),"grant read/write");
        child_checks+=exchange(socks[0],IMPORT_RW,nonce);verify(p,++nonce);
        for(unsigned round=0;round<8;round++) {
                nonce++;fill(p,nonce);child_checks+=exchange(socks[0],ROUNDTRIP,nonce);verify(p,++nonce);
                u=object;u.target_pid=worker;
                need(!ioctl(control,CAPCXL_PID_WITHDRAW,&u),"repeated withdrawal");
                child_checks+=exchange(socks[0],WITHDRAWN,nonce);verify(p,nonce);
                u=object;u.target_pid=worker;u.rights=3;
                need(!ioctl(control,CAPCXL_PID_GRANT,&u),"repeated grant");
                child_checks+=exchange(socks[0],IMPORT_RW,nonce);verify(p,++nonce);
        }
        need(!ioctl(control,CAPCXL_PID_DESTROY,&object),"destroy shared object");owner_live=0;
        fault_at(p,0,SIGBUS);child_checks+=exchange(socks[0],DESTROYED,nonce);
        need(waitpid(worker,&status,0)==worker && WIFEXITED(status) && WEXITSTATUS(status)==0,"child completed");
        pid_t recipient=worker;worker=-1;
        munmap((void *)p,object.bytes);close(object.fd);close(control);close(socks[0]);
        printf("PID_WINDOWS_RESULT {\"passed\":true,\"native_cxl_hardware\":%s,\"model\":%s,\"owner_pid\":%d,\"recipient_pid\":%d,\"owner_checks\":%d,\"recipient_checks\":%d,\"object_bytes\":65536,\"hardware_windows\":2,\"same_object_key\":true,\"grant_cycles\":10,\"withdrawals\":9,\"untrusted_os_enforcement\":false,\"lam_key_transport\":false}\n",
               model?"false":"true",model?"true":"false",owner_pid,recipient,checks,child_checks);
        return 0;
}
