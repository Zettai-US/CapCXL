// Real allocator integration: warm permissions must not survive mutation.
#include "cxlalloc.h"
#include <atomic>
#include <cassert>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <thread>
#include <vector>
#include <sys/wait.h>
#include <unistd.h>
#include <pthread.h>
#include <cerrno>
extern "C" bool capcxl_tigon_permitted(const void*,size_t,unsigned);
extern "C" void capcxl_tigon_set_perms(void*,unsigned);
static void require_at(bool ok,int line){if(!ok){std::fprintf(stderr,"PERMISSION_ORACLE_FAILED line=%d\n",line);std::abort();}}
#define require(value) require_at((value),__LINE__)
static int fork_pipe[2];
static void *fork_target;
static bool fork_probe_enabled=false;
// Register BEFORE the adapter: parent handlers run in registration order.
// The child mutates shared metadata before the adapter's parent handler.
// Correct fallback must therefore have started in its prepare handler.
static void check_early_parent(){
 if(!fork_probe_enabled)return;
 char value=0;ssize_t n;
 do{n=read(fork_pipe[0],&value,1);}while(n<0&&errno==EINTR);
 require(n==1 && value=='d');
 require(!capcxl_tigon_permitted(fork_target,8,1));
}
int main(){
 require(pthread_atfork(nullptr,check_early_parent,nullptr)==0);
 cxlalloc_init_backend("mmap");cxlalloc_init("/dev/dax0.0",1UL<<30,0,1,0,1);
 void *p=cxlalloc_malloc(64);
 for(int i=0;i<100;i++){
  require(capcxl_tigon_permitted(p,64,1));require(capcxl_tigon_permitted(p,64,2));
 }
 require(!capcxl_tigon_permitted((char*)p+63,2,1));
 require(!capcxl_tigon_permitted(p,SIZE_MAX,1));
 require(!capcxl_tigon_permitted(p,8,4));
 require(!capcxl_tigon_permitted(p,8,0));
 // A page index is only a candidate selector. Distinct objects on one page
 // retain their own bounds/rights, and one object can span several pages.
 void *big=cxlalloc_malloc(8192),*neighbour=cxlalloc_malloc(64);
 capcxl_tigon_set_perms(neighbour,1);
 for(int i=0;i<100;i++){
  require(capcxl_tigon_permitted((char*)big+4090,128,3));
  require(capcxl_tigon_permitted((char*)big+8191,1,1));
  require(!capcxl_tigon_permitted((char*)big+8191,2,1));
  require(capcxl_tigon_permitted(neighbour,64,1));
  require(!capcxl_tigon_permitted(neighbour,64,2));
 }
 cxlalloc_free(big);cxlalloc_free(neighbour);
 // Synchronize after each mutation: the next access must see its effect.
 std::atomic<unsigned> phase{0},done{0};std::vector<std::thread> workers;
 for(unsigned i=0;i<4;i++)workers.emplace_back([&]{
  for(unsigned step=0;step<20;step++){
   while(phase.load(std::memory_order_acquire)!=step+1)std::this_thread::yield();
   for(int n=0;n<1000;n++){
    require(capcxl_tigon_permitted(p,64,1));
    require(capcxl_tigon_permitted(p,64,2)==(step%2==0));
   }
   done.fetch_add(1,std::memory_order_release);
  }
 });
 for(unsigned step=0;step<20;step++){
  capcxl_tigon_set_perms(p,step%2==0?3:1);
  phase.store(step+1,std::memory_order_release);
  while(done.load(std::memory_order_acquire)!=4*(step+1))std::this_thread::yield();
 }
 for(auto &t:workers)t.join();
 require(!capcxl_tigon_permitted(p,8,2));
 require(capcxl_tigon_permitted(p,64,1)); // Warm this thread before free.
 cxlalloc_free(p);require(!capcxl_tigon_permitted(p,8,1));
 void *q=cxlalloc_malloc(64);capcxl_tigon_set_perms(q,1);
 require(capcxl_tigon_permitted(q,64,1));require(!capcxl_tigon_permitted(q,8,2));
 // The cache is explicitly single-process. Fork disables it in BOTH copies;
 // a child changing shared allocator metadata must not leave a parent hit.
 require(pipe(fork_pipe)==0);fork_target=q;fork_probe_enabled=true;
 pid_t child=fork();require(child>=0);
 if(child==0){cxlalloc_free(q);char done='d';require(write(fork_pipe[1],&done,1)==1);_exit(0);}
 int status;require(waitpid(child,&status,0)==child && WIFEXITED(status) && WEXITSTATUS(status)==0);
 require(!capcxl_tigon_permitted(q,8,1));
 close(fork_pipe[0]);close(fork_pipe[1]);
 cxlalloc_close();require(!capcxl_tigon_permitted(q,8,1));
 puts("TIGON_PERMISSION_CACHE_PASS: warm bounds/rights, 20 cross-thread revocations, free/reuse, early-parent fork fallback, close");
}
