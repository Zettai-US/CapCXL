// Actual allocator oracle: one physical allocation, independent subrange retirement.
#include "cxlalloc.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <sys/wait.h>
#include <sys/resource.h>
#include <unistd.h>
extern "C" void capcxl_tigon_alloc_pair(size_t,size_t,void**,void**);
extern "C" bool capcxl_tigon_permitted(const void*,size_t,unsigned);
extern "C" void capcxl_tigon_set_perms(void*,unsigned);
static void check(bool value){if(!value)std::abort();}
int main(){
 rlimit limit{0,0};setrlimit(RLIMIT_CORE,&limit);
 cxlalloc_init_backend("mmap");cxlalloc_init("unused",1UL<<28,0,1,0,1);
 for(int order=0;order<2;++order){
  void *meta,*data;capcxl_tigon_alloc_pair(13,1024,&meta,&data);
  check((uintptr_t)data-(uintptr_t)meta==16);
  for(int n=0;n<100;++n){check(capcxl_tigon_permitted(meta,13,3));check(capcxl_tigon_permitted(data,1024,3));}
  check(!capcxl_tigon_permitted((char*)meta-1,1,1));
  check(!capcxl_tigon_permitted(meta,14,1)); // padding does not acquire rights
  check(!capcxl_tigon_permitted(meta,1040,1)); // no merging logical bounds
  check(!capcxl_tigon_permitted((char*)data+1023,2,1));
  check(!capcxl_tigon_permitted(data,SIZE_MAX,1));
  capcxl_tigon_set_perms(data,1);
  check(capcxl_tigon_permitted(meta,13,1)&&!capcxl_tigon_permitted(data,1024,2));
  capcxl_tigon_set_perms(meta,3);
  void *first=order?data:meta,*last=order?meta:data;
  cxlalloc_free(first);check(!capcxl_tigon_permitted(first,1,1));
  check(capcxl_tigon_permitted(last,1,3));
  capcxl_tigon_set_perms(last,0);check(!capcxl_tigon_permitted(last,1,1));
  cxlalloc_free(last);check(!capcxl_tigon_permitted(last,1,1));
 }
 // A child retiring one subrange must be visible to the parent's fallback.
 void *a,*b;capcxl_tigon_alloc_pair(8,64,&a,&b);
 check(capcxl_tigon_permitted(a,8,1)&&capcxl_tigon_permitted(b,64,1));
 pid_t child=fork();check(child>=0);
 if(!child){cxlalloc_free(a);_exit(0);}
 int status;check(waitpid(child,&status,0)==child&&WIFEXITED(status)&&!WEXITSTATUS(status));
 check(!capcxl_tigon_permitted(a,1,1)&&capcxl_tigon_permitted(b,64,3));
 cxlalloc_free(b);check(!capcxl_tigon_permitted(b,1,1));
 child=fork();check(child>=0);
 if(!child){void *x,*y;capcxl_tigon_alloc_pair(8,SIZE_MAX,&x,&y);_exit(0);}
 check(waitpid(child,&status,0)==child&&WIFSIGNALED(status)&&WTERMSIG(status)==SIGABRT);
 cxlalloc_close();puts("TIGON_FUSED_OBJECT_PASS: subranges, both retirement orders, revocation, shared fork state, overflow");
}
