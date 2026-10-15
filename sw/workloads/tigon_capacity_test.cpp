// Large mapping bounds are independent of object permissions. Exercise offsets
// above the old 1 GiB constant and reject unallocated high-arena memcpy access.
#include "cxlalloc.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <initializer_list>
#include <vector>
#include <x86intrin.h>
#include <sys/wait.h>
#include <sys/resource.h>
#include <unistd.h>
extern "C" void *capcxl_tigon_memcpy(void*,const void*,size_t);
extern "C" bool capcxl_tigon_permitted(const void*,size_t,unsigned);
static void check(bool value){if(!value)std::abort();}
int main(){
 rlimit limit{0,0};setrlimit(RLIMIT_CORE,&limit);
 const char *text=std::getenv("CAPCXL_ARENA_BYTES");check(text);
 const uint64_t bytes=std::strtoull(text,nullptr,10);check(bytes>1ULL<<30);
 cxlalloc_init_backend("mmap");cxlalloc_init("unused",1ULL<<28,0,1,0,1);
 void *object=cxlalloc_malloc(64);uint64_t off=0;
 check(cxlalloc_pointer_to_offset(object,&off));check(cxlalloc_offset_to_pointer(off)==object);
 check(capcxl_tigon_permitted(object,64,3));
 uintptr_t base=(uintptr_t)cxlalloc_offset_to_pointer(0);
 for(uint64_t x: {uint64_t(1)<<30,bytes-1}){
  void *p=cxlalloc_offset_to_pointer(x);check((uintptr_t)p==base+x);
  check(cxlalloc_pointer_to_offset(p,&off)&&off==x);
  check(!capcxl_tigon_permitted(p,1,1));
 }
 check(!cxlalloc_pointer_to_offset((void*)(base-1),&off));
 check(!cxlalloc_pointer_to_offset((void*)(base+bytes),&off));
 check(!cxlalloc_pointer_to_offset(object,nullptr));
 for(int kind=0;kind<2;kind++){
  pid_t child=fork();check(child>=0);
  if(!child){
   if(kind==0)cxlalloc_offset_to_pointer(bytes);
   else {char dst;capcxl_tigon_memcpy(&dst,(void*)(base+(1ULL<<30)),1);}
   _exit(0);
  }
  int status;check(waitpid(child,&status,0)==child&&WIFSIGNALED(status)&&WTERMSIG(status)==SIGABRT);
 }
 // The upstream capability has 32-bit per-object bounds and a 64-bit offset.
 // Fill the aggregate arena with representable objects, then independently
 // validate their first/last words after writeback, including offsets >16 GiB.
 constexpr uint64_t chunk=1ULL<<30;
 const size_t chunks=size_t(bytes/chunk-1);
 std::vector<void*> large;
 for(size_t i=0;i<chunks;i++){
  void *p=cxlalloc_malloc(chunk);large.push_back(p);
  check(cxlalloc_pointer_to_offset(p,&off)&&cxlalloc_offset_to_pointer(off)==p);
  char *last=(char*)p+chunk-sizeof(uint64_t);
  check(cxlalloc_pointer_to_offset(last,&off)&&cxlalloc_offset_to_pointer(off)==last);
  check(capcxl_tigon_permitted(p,chunk,3));
  check(!capcxl_tigon_permitted((char*)p+chunk,1,1));
  uint64_t first_value=0x1234567800000000ULL+i,last_value=~first_value;
  capcxl_tigon_memcpy(p,&first_value,sizeof(first_value));
  capcxl_tigon_memcpy(last,&last_value,sizeof(last_value));
  _mm_clflush(p);_mm_clflush(last);
 }
 _mm_mfence();
 for(size_t i=0;i<large.size();i++){
  uint64_t first_value=0,last_value=0;
  capcxl_tigon_memcpy(&first_value,large[i],sizeof(first_value));
  capcxl_tigon_memcpy(&last_value,(char*)large[i]+chunk-sizeof(last_value),sizeof(last_value));
  check(first_value==0x1234567800000000ULL+i && last_value==~first_value);
 }
 for(void *p:large){cxlalloc_free(p);check(!capcxl_tigon_permitted(p,1,1));}
 cxlalloc_free(object);cxlalloc_close();
 check(!cxlalloc_pointer_to_offset(object,&off));
 printf("TIGON_CAPACITY_PASS bytes=%llu allocated_payload_bytes=%llu objects=%zu high_offsets unallocated_access_rejected one_past_end_rejected\n",(unsigned long long)bytes,(unsigned long long)(chunks*chunk),chunks);
}
