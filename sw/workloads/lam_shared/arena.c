/* SPDX-License-Identifier: MIT
 * Functional/performance fixture. UC CXL payload, shared DRAM synchronization.
 * One arena is one hardware-authorized object. No per-record isolation claim.
 */
#define _GNU_SOURCE
#include "arena.h"
#include "capcxl_shared_malloc.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/wait.h>
#include <sys/syscall.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <sys/file.h>
#include <signal.h>
#include <setjmp.h>
#include <pthread.h>
#include <sched.h>
#include <time.h>
#include <poll.h>
#include <dlfcn.h>
#define TAG_MASK (UINT64_C(63)<<57)
#define LOCKS 16384
struct sample { uint64_t ops,ns,sum; };
struct control {
 pthread_mutex_t barrier_mutex;
 pthread_cond_t barrier_cond;
 unsigned barrier_count,barrier_generation;
 pthread_mutex_t locks[LOCKS];
 unsigned next_lock;
 struct sample sample[2];
 uint64_t start[2],stop[2],import_ns,owner_ptr,child_ptr;
 int pregrant_denied,revoked_fault;
 char scratch[2<<20];
};
static struct control *ctl;
static size_t bytes,mapped_bytes,used=4096,control_used;
static void *base,*owner_base;
#ifdef CAPCXL_RAW_ARENA
static const int native=0;
#else
static int native;
#endif
static int lam,role,memfd=-1,channels[2][2],opened;
static int raw_dax,file_fixture;
static pid_t owner,child_pid=-1;
static uint64_t create_ns,grant_ns,withdraw_ns;
static struct capcxl_shared_ticket ticket;
static void *(*shared_malloc)(size_t);
static void (*shared_free)(void *);
static sigjmp_buf fault_env;
static volatile sig_atomic_t expect_fault;
void bs_require(int ok,const char *what){if(!ok){fprintf(stderr,"LAM_WORKLOAD_FAIL %s errno=%d\n",what,errno);exit(1);}}
uint64_t bs_now(void){struct timespec t;bs_require(!clock_gettime(CLOCK_MONOTONIC_RAW,&t),"clock");return t.tv_sec*UINT64_C(1000000000)+t.tv_nsec;}
static void cleanup(void){
 if(getpid()==owner && child_pid>0){kill(child_pid,SIGTERM);waitpid(child_pid,NULL,0);child_pid=-1;}
 if(opened && native && base && (getpid()==owner || base!=owner_base)){shared_free(base);base=NULL;capcxl_shared_close();}
}
static void byte_send(int fd,char x){bs_require(write(fd,&x,1)==1,"pipe write");}
static char byte_recv(int fd){struct pollfd p={fd,POLLIN,0};bs_require(poll(&p,1,120000)==1,"pipe timeout");char x;bs_require(read(fd,&x,1)==1,"pipe read");return x;}
static void tag_enable(void){
 unsigned long mask=~0UL;
 long rc=syscall(SYS_arch_prctl,0x4001,&mask);
#ifdef CAPCXL_DAX_FILE_FIXTURE
 /* A file/DRAM correctness test may run on a kernel with no LAM support.
  * This exception is absent from every hardware experiment binary. */
 if(rc && errno==EINVAL && !lam)return;
#endif
 bs_require(!rc,"LAM mask query");
 if(lam){bs_require(!syscall(SYS_arch_prctl,0x4002,6UL),"enable LAM U57");bs_require(!syscall(SYS_arch_prctl,0x4001,&mask)&&mask==~TAG_MASK,"LAM exact mask");}
 else bs_require(mask==~0UL,"unexpected LAM in control");
}
/* This path never substitutes DRAM for a missing DAX device. The separate
 * compile-time fixture is for mmap/IPC/data-oracle tests only. A hardware
 * runner must additionally attest the lab-image bypass before opening it. */
static void dax_open(void){
 const char *path=getenv("CAPCXL_DAX_DEVICE");
 bs_require(path && *path,"explicit DAX device");
 memfd=open(path,O_RDWR|O_CLOEXEC|O_NOFOLLOW);bs_require(memfd>=0,"DAX open");
 struct stat st;bs_require(!fstat(memfd,&st),"DAX stat");
 if(file_fixture){
#ifdef CAPCXL_DAX_FILE_FIXTURE
  bs_require(S_ISREG(st.st_mode) && st.st_size>=(64L<<20),"fixture file size");
#else
  bs_require(0,"file fixture excluded from hardware binary");
#endif
 }else{
  bs_require(S_ISCHR(st.st_mode),"DAX must be a character device");
  char sys[160],target[4096];
  snprintf(sys,sizeof(sys),"/sys/dev/char/%u:%u/subsystem",major(st.st_rdev),minor(st.st_rdev));
  ssize_t len=readlink(sys,target,sizeof(target)-1);bs_require(len>0,"DAX subsystem");target[len]=0;
  const char *tail=strrchr(target,'/');bs_require(tail&&!strcmp(tail,"/dax"),"actual device DAX required");
  snprintf(sys,sizeof(sys),"/sys/dev/char/%u:%u/align",major(st.st_rdev),minor(st.st_rdev));
  FILE *f=fopen(sys,"r");unsigned long align=0;bs_require(f&&fscanf(f,"%lu",&align)==1,"DAX alignment");fclose(f);
  bs_require(align && !(align&(align-1)) && align<=(2UL<<20),"supported DAX alignment");
  const char *fd=getenv("CAPCXL_MALLOC_LOCK_FD");bs_require(fd&&*fd,"exclusive policy lock required");
  char *end;long n=strtol(fd,&end,10);struct stat actual,expected;
  bs_require(!*end&&n>=0&&n<=INT32_MAX&&!fstat(n,&actual)&&
    !stat("/run/lock/capcxl-0000:3b:00.0.lock",&expected)&&actual.st_ino==expected.st_ino&&
    actual.st_dev==expected.st_dev&&!flock(n,LOCK_EX|LOCK_NB),"policy lock identity");
 }
 /* Preserve the same requested arena footprint; only the mapping length
  * rounds to 2 MiB for device-DAX VMA alignment. */
 mapped_bytes=(bytes+(2UL<<20)-1)&~((2UL<<20)-1);
 base=mmap(NULL,mapped_bytes,PROT_READ|PROT_WRITE,MAP_SHARED,memfd,0);
 bs_require(base!=MAP_FAILED,"DAX map");memset(base,0,bytes);
}
static void dax_flush(void){
 /* No authority/cache-mode switch is permitted while a WB alias is dirty.
  * This is outside timing; both workers have completed before the flush.
  * A cold boot is still required before switching WB to the UC experiment. */
 if(raw_dax&&!file_fixture){
  for(size_t i=0;i<mapped_bytes;i+=64)__asm__ volatile("clflush (%0)"::"r"((char*)base+i):"memory");
  __asm__ volatile("mfence":::"memory");
 }
}
static void pin(int which){const char *v=getenv(which?"CAPCXL_BENCH_CPU1":"CAPCXL_BENCH_CPU0");bs_require(v!=NULL,"CPU assignment");cpu_set_t set;CPU_ZERO(&set);CPU_SET(atoi(v),&set);bs_require(!sched_setaffinity(0,sizeof(set),&set),"CPU pin");}
void bs_open(size_t n){
 bs_require(!opened && n>=4096 && n<=(60UL<<20),"arena size");
 const char *b=getenv("CAPCXL_BENCH_BACKEND"),*l=getenv("CAPCXL_BENCH_LAM");
 bs_require(b&&l&&(!strcmp(b,"cxl")||!strcmp(b,"dram")||!strcmp(b,"dax")||!strcmp(b,"dax-file-fixture"))&&(!strcmp(l,"on")||!strcmp(l,"off")),"explicit modes");
#ifdef CAPCXL_RAW_ARENA
 bs_require(strcmp(b,"cxl")!=0,"raw arena cannot enable CapCXL protection");
#else
 native=!strcmp(b,"cxl");
#endif
 file_fixture=!strcmp(b,"dax-file-fixture");raw_dax=!strcmp(b,"dax")||file_fixture;
#ifndef CAPCXL_DAX_FILE_FIXTURE
 bs_require(!file_fixture,"file fixture excluded from hardware binary");
#endif
 lam=!strcmp(l,"on");bs_require(!raw_dax||!lam,"unprotected DAX has no LAM handle");
 bytes=(n+4095)&~4095UL;mapped_bytes=bytes;owner=getpid();pin(0);
 struct rlimit limit={0,0};setrlimit(RLIMIT_CORE,&limit);
 ctl=mmap(NULL,sizeof(*ctl),PROT_READ|PROT_WRITE,MAP_SHARED|MAP_ANONYMOUS,-1,0);bs_require(ctl!=MAP_FAILED,"DRAM control");memset(ctl,0,sizeof(*ctl));
 pthread_mutexattr_t ma;pthread_mutexattr_init(&ma);pthread_mutexattr_setpshared(&ma,PTHREAD_PROCESS_SHARED);
 for(unsigned i=0;i<LOCKS;i++)bs_require(!pthread_mutex_init(&ctl->locks[i],&ma),"mutex init");
 bs_require(!pthread_mutex_init(&ctl->barrier_mutex,&ma),"barrier mutex");pthread_mutexattr_destroy(&ma);
 pthread_condattr_t ca;pthread_condattr_init(&ca);pthread_condattr_setpshared(&ca,PTHREAD_PROCESS_SHARED);bs_require(!pthread_cond_init(&ctl->barrier_cond,&ca),"barrier cond");pthread_condattr_destroy(&ca);
 uint64_t start=bs_now();
 if(native){
  const char *f=getenv("CAPCXL_MALLOC_LOCK_FD");bs_require(f!=NULL,"policy lock fd");
  bs_require(!capcxl_shared_open("/dev/capcxl-windows",atoi(f),0,64UL<<20,lam?CAPCXL_LAM_REQUIRED:CAPCXL_LAM_OFF),"shared open");
  void *h=dlopen("libcapcxl_shared_malloc.so",RTLD_NOW|RTLD_LOCAL);bs_require(h!=NULL,"runtime library");
  shared_malloc=dlsym(h,"malloc");shared_free=dlsym(h,"free");bs_require(shared_malloc&&shared_free,"malloc ABI symbols");
  capcxl_shared_scope(1);base=shared_malloc(bytes);capcxl_shared_scope(0);bs_require(base!=NULL,"CXL malloc");
  bs_require(!capcxl_shared_export(base,&ticket),"export arena key");
 }else if(raw_dax){
  tag_enable();dax_open();
 }else{
  tag_enable();memfd=memfd_create("capcxl-lam-dram-control",MFD_CLOEXEC);bs_require(memfd>=0&&!ftruncate(memfd,bytes),"DRAM memfd");
  base=mmap(NULL,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,memfd,0);bs_require(base!=MAP_FAILED,"DRAM map");
  base=(void*)((uintptr_t)base|(lam?(UINT64_C(1)<<57):0));memset(base,0,bytes);
 }
 create_ns=bs_now()-start;owner_base=base;opened=1;atexit(cleanup);
 bs_require(!!((uintptr_t)base&TAG_MASK)==lam,"owner tagged pointer");
 ctl->owner_ptr=(uintptr_t)base;
}
void *bs_base(void){return base;}
size_t bs_bytes(void){return bytes;}
size_t bs_used(void){return used;}
int bs_role(void){return role;}
int bs_lam(void){return lam;}
void *bs_alloc(size_t n,size_t align){bs_require(getpid()==owner && n && align && !(align&(align-1)),"setup allocation");size_t off=(used+align-1)&~(align-1);bs_require(off<=bytes&&n<=bytes-off,"arena exhaustion");used=off+n;return(char*)base+off;}
void *bs_control_alloc(size_t n,size_t align){bs_require(getpid()==owner&&align&&!(align&(align-1)),"control allocation");size_t off=(control_used+align-1)&~(align-1);bs_require(off<=sizeof(ctl->scratch)&&n<=sizeof(ctl->scratch)-off,"control exhaustion");control_used=off+n;return ctl->scratch+off;}
void bs_prepare(void){bs_require(!pipe(channels[0])&&!pipe(channels[1]),"pipes");}
void bs_parent(pid_t child,unsigned rights){
 bs_require(child>0,"fork");child_pid=child;close(channels[0][0]);close(channels[1][1]);
 /* The full key is transmitted explicitly, not reconstructed from LAM. */
 bs_require(write(channels[0][1],&ticket,sizeof(ticket))==sizeof(ticket),"ticket IPC");
 bs_require(byte_recv(channels[1][0])=='D',"pregrant handshake");uint64_t start=bs_now();
 if(native)bs_require(!capcxl_shared_grant(base,child,rights),"grant recipient");
 grant_ns=native?bs_now()-start:0;byte_send(channels[0][1],'G');bs_require(byte_recv(channels[1][0])=='I',"import handshake");
}
void bs_child(void){
 role=1;pin(1);close(channels[0][1]);close(channels[1][0]);
 bs_require(read(channels[0][0],&ticket,sizeof(ticket))==sizeof(ticket),"ticket receive");
 if(native){errno=0;void *p=capcxl_shared_import(&ticket);bs_require(!p&&errno==EACCES,"same key before grant denied");ctl->pregrant_denied=1;}
 byte_send(channels[1][1],'D');bs_require(byte_recv(channels[0][0])=='G',"grant handshake");uint64_t start=bs_now();
 if(native){base=capcxl_shared_import(&ticket);bs_require(base!=NULL,"import");}
 else{
  void *raw=(void*)((uintptr_t)base&~TAG_MASK);bs_require(mmap(raw,mapped_bytes,PROT_NONE,MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED,-1,0)==raw,"old VA tombstone");
  base=mmap(NULL,mapped_bytes,PROT_READ|PROT_WRITE,MAP_SHARED,memfd,0);bs_require(base!=MAP_FAILED,"recipient shared map");base=(void*)((uintptr_t)base|(lam?(UINT64_C(2)<<57):0));
 }
 ctl->import_ns=bs_now()-start;ctl->child_ptr=(uintptr_t)base;
 bs_require(((uintptr_t)base&~TAG_MASK)!=((uintptr_t)owner_base&~TAG_MASK),"different recipient VA");
 bs_require(!!((uintptr_t)base&TAG_MASK)==lam,"recipient tagged pointer");byte_send(channels[1][1],'I');
}
int bs_fork(unsigned rights){bs_prepare();pid_t p=fork();if(!p)bs_child();else bs_parent(p,rights);return role;}
void bs_barrier(void){
 bs_require(!pthread_mutex_lock(&ctl->barrier_mutex),"barrier lock");unsigned generation=ctl->barrier_generation;
 if(++ctl->barrier_count==2){ctl->barrier_count=0;ctl->barrier_generation++;pthread_cond_broadcast(&ctl->barrier_cond);}
 else{struct timespec deadline;clock_gettime(CLOCK_REALTIME,&deadline);deadline.tv_sec+=120;
  while(generation==ctl->barrier_generation){int rc=pthread_cond_timedwait(&ctl->barrier_cond,&ctl->barrier_mutex,&deadline);if(rc){pthread_mutex_unlock(&ctl->barrier_mutex);bs_require(0,"barrier timed out");}}
 }pthread_mutex_unlock(&ctl->barrier_mutex);
}
unsigned bs_new_lock(void){bs_require(ctl->next_lock<LOCKS&&getpid()==owner,"lock count");return ctl->next_lock++;}
void bs_lock(unsigned i){bs_require(i<LOCKS&&!pthread_mutex_lock(&ctl->locks[i]),"DRAM lock");}
void bs_unlock(unsigned i){bs_require(i<LOCKS&&!pthread_mutex_unlock(&ctl->locks[i]),"DRAM unlock");}
void bs_record(uint64_t operations,uint64_t ns,uint64_t checksum){ctl->sample[role]=(struct sample){operations,ns,checksum};ctl->stop[role]=bs_now();ctl->start[role]=ctl->stop[role]-ns;}
void bs_record_span(uint64_t operations,uint64_t start,uint64_t end,uint64_t checksum){bs_require(end>start,"timed span");ctl->sample[role]=(struct sample){operations,end-start,checksum};ctl->start[role]=start;ctl->stop[role]=end;}
static void signal_fault(int sig){if(expect_fault){expect_fault=0;siglongjmp(fault_env,1);}_exit(128+sig);}
void bs_finish(const char *family,const char *config){
 bs_barrier();
 if(role){
  byte_send(channels[1][1],'F');bs_require(byte_recv(channels[0][0])=='R',"revoke handshake");
  if(native){struct sigaction sa={0},oldsegv,oldbus;sa.sa_handler=signal_fault;sigemptyset(&sa.sa_mask);sigaction(SIGSEGV,&sa,&oldsegv);sigaction(SIGBUS,&sa,&oldbus);
   if(!sigsetjmp(fault_env,1)){expect_fault=1;volatile unsigned char value=*(volatile unsigned char*)base;(void)value;expect_fault=0;bs_require(0,"revoked mapping remained readable");}
   ctl->revoked_fault=1;sigaction(SIGSEGV,&oldsegv,NULL);sigaction(SIGBUS,&oldbus,NULL);
   shared_free(base);base=NULL;bs_require(!capcxl_shared_close(),"recipient close");
  }
  byte_send(channels[1][1],'X');_exit(0);
 }
 bs_require(byte_recv(channels[1][0])=='F',"recipient done");uint64_t start=bs_now();
 if(native)bs_require(!capcxl_shared_withdraw(base,child_pid),"withdraw recipient");withdraw_ns=native?bs_now()-start:0;
 byte_send(channels[0][1],'R');bs_require(byte_recv(channels[1][0])=='X',"stale mapping check");int status;pid_t child=child_pid;bs_require(waitpid(child,&status,0)==child&&WIFEXITED(status)&&WEXITSTATUS(status)==0,"recipient exit");child_pid=-1;
 uint64_t teardown_start=bs_now();
 if(raw_dax){dax_flush();bs_require(!munmap(base,mapped_bytes),"DAX unmap");base=NULL;bs_require(!close(memfd),"DAX close");memfd=-1;}
 if(native){shared_free(base);base=NULL;struct capcxl_shared_stats s;bs_require(!capcxl_shared_get_stats(&s)&&!s.live_objects,"no arena leak");bs_require(!capcxl_shared_close(),"owner close");}
 uint64_t teardown_ns=bs_now()-teardown_start;
 uint64_t first=ctl->start[0]<ctl->start[1]?ctl->start[0]:ctl->start[1],last=ctl->stop[0]>ctl->stop[1]?ctl->stop[0]:ctl->stop[1];
 printf("LAM_WORKLOAD_RESULT {\"passed\":true,\"family\":\"%s\",\"config\":%s,\"backend\":\"%s\",\"lam_enabled\":%s,\"owner_pid\":%d,\"recipient_pid\":%d,\"arena_bytes\":%zu,\"used_bytes\":%zu,\"control_bytes\":%zu,\"owner_tagged\":%s,\"recipient_tagged\":%s,\"different_va\":true,\"pregrant_denied\":%s,\"revoked_fault\":%s,\"create_ns\":%lu,\"grant_ns\":%lu,\"import_ns\":%lu,\"withdraw_ns\":%lu,\"wall_ns\":%lu,\"operations\":%lu,\"workers\":[{\"ns\":%lu,\"operations\":%lu,\"checksum\":%lu},{\"ns\":%lu,\"operations\":%lu,\"checksum\":%lu}],\"key_transport\":\"%s\",\"cache_type\":\"%s\",\"mapped_bytes\":%zu,\"teardown_ns\":%lu,\"file_fixture\":%s,\"per_load_tag_transport\":false,\"untrusted_os_enforcement\":false}\n",family,config,native?"cxl":file_fixture?"dax-file-fixture":raw_dax?"dax":"dram",lam?"true":"false",owner,child,bytes,used,sizeof(*ctl),ctl->owner_ptr&TAG_MASK?"true":"false",ctl->child_ptr&TAG_MASK?"true":"false",ctl->pregrant_denied?"true":"false",ctl->revoked_fault?"true":"false",create_ns,grant_ns,ctl->import_ns,withdraw_ns,last-first,ctl->sample[0].ops+ctl->sample[1].ops,ctl->sample[0].ns,ctl->sample[0].ops,ctl->sample[0].sum,ctl->sample[1].ns,ctl->sample[1].ops,ctl->sample[1].sum,native?"grant_import_control_path":"none",native?"UC":"WB",mapped_bytes,teardown_ns,file_fixture?"true":"false");
 fflush(stdout);opened=0;
}
