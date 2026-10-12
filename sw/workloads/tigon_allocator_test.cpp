#include "cxlalloc.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <sys/wait.h>
#include <sys/resource.h>
#include <unistd.h>
extern "C" void capcxl_tigon_check(const void*,size_t,unsigned);
static void check(bool b){if(!b)abort();}
int main(){
 struct rlimit limit={0,0};setrlimit(RLIMIT_CORE,&limit);
 cxlalloc_init_backend("mmap");cxlalloc_init("/dev/dax0.0",1UL<<30,0,1,0,1);
 auto p=(uint64_t*)cxlalloc_malloc(64);p[0]=0x12345678;
 capcxl_tigon_check(p,64,1);capcxl_tigon_check(p,64,2);
 uint64_t off;check(cxlalloc_pointer_to_offset(p,&off)&&cxlalloc_offset_to_pointer(off)==p);
 cxlalloc_set_root(1,p);check(cxlalloc_get_root(1)==p);
 for(int test=0;test<3;test++){
  pid_t pid=fork();check(pid>=0);
  if(!pid){if(test==0)capcxl_tigon_check((char*)p+63,2,1);if(test==1)capcxl_tigon_check(p,8,4);if(test==2){cxlalloc_free(p);capcxl_tigon_check(p,8,1);} _exit(0);}
  int status;check(waitpid(pid,&status,0)==pid);check(WIFSIGNALED(status)&&WTERMSIG(status)==SIGABRT);
  // Child freeing is shared-region metadata; issue a new object afterward.
  if(test==2)break;
 }
 puts("TIGON_ALLOCATOR_PASS: actual mapping, offset roundtrip, boundary, permission and revoked-pointer denial");
 return 0;
}
