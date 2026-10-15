/* Single-process Tigon adapter to the already validated Kaustav allocator.
 * Object capabilities are checked on migrated-row access (including cache
 * hits) and shared data copies, not every C++ dereference. Cross-host
 * persistence and original Rust allocator costs
 * are outside this experiment. */
#include "cxlalloc.h"
#include <shm_alloc.h>
#include <shm_cap.h>
#include <atomic>
#include <map>
#include <mutex>
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <cassert>
#include <array>
#include <vector>
#include <limits>
#include <cerrno>
#include <pthread.h>
#include <new>
#include <shared_mutex>
#include <x86intrin.h>
struct Obj {
 uint64_t id;size_t size;shm_cap_t cap;
 // Optional co-allocation: metadata and data retain distinct live subranges.
 size_t first_size=0,split=0;
};
struct PairState {std::atomic<uint64_t> live;};
static_assert(sizeof(PairState)==8,"Pair header layout");
static shm_region_t *region;
static std::once_flag once;
static std::map<uintptr_t,Obj> objects;
static std::shared_timed_mutex mutex;
static void *roots[64];
static bool checking;
static bool fuse_objects=false;
static size_t arena_bytes=0;
// Conservative permission reuse for this single-process trusted adapter.
// Hits retain the same shared lock as uncached validation. Every mutation
// invalidates all cached authorizations before releasing the exclusive lock.
// There is no lock-free lifetime extension or cross-process cache coherence.
struct PermissionEntry {uintptr_t base=0;size_t size=0;uint64_t version=0;unsigned rights=0;};
static thread_local std::vector<PermissionEntry> permissions;
static thread_local std::vector<unsigned char> replacements;
static uint64_t policy_version=1; // Protected by mutex; never allowed to wrap.
static unsigned cache_entries=0,cache_ways=0,cache_sets=0;
static std::atomic<bool> cache_process_local{true};
static std::atomic<uint64_t> permission_hits{0},permission_misses{0};
static void disable_cache_after_fork(){cache_process_local.store(false);}
static std::atomic<uint64_t> read_calls{0},write_calls{0},read_bytes{0},write_bytes{0};
static std::atomic<uint64_t> auth_reads{0},auth_writes{0};
static void insist(bool b){if(!b){std::fputs("CAPCXL_TIGON_CHECK_FAILED\n",stderr);abort();}}
struct ThreadStats {uint64_t reads=0,writes=0,rbytes=0,wbytes=0,areads=0,awrites=0,hits=0,misses=0;~ThreadStats(){read_calls+=reads;write_calls+=writes;read_bytes+=rbytes;write_bytes+=wbytes;auth_reads+=areads;auth_writes+=awrites;permission_hits+=hits;permission_misses+=misses;}};
static thread_local ThreadStats stats;
static void report_storage();
static void report(){report_storage();std::fprintf(stderr,"CAPCXL_TIGON {\"app_check\":%d,\"scc_reads\":%lu,\"scc_writes\":%lu,\"read_bytes\":%lu,\"write_bytes\":%lu,\"request_reads\":%lu,\"request_writes\":%lu,\"objects\":%zu,\"permission_cache_entries\":%u,\"permission_cache_ways\":%u,\"permission_cache_bytes_per_thread\":%zu,\"permission_policy_version\":%lu,\"permission_cache_hits\":%lu,\"permission_cache_misses\":%lu,\"permission_cache_process_local\":%s}\n",checking,read_calls.load(),write_calls.load(),read_bytes.load(),write_bytes.load(),auth_reads.load(),auth_writes.load(),objects.size(),cache_entries,cache_ways,cache_entries*sizeof(PermissionEntry)+cache_sets,policy_version,permission_hits.load(),permission_misses.load(),cache_process_local.load()?"true":"false");}
static uintptr_t physical_base(uintptr_t base,const Obj &o){return base-(o.split?sizeof(PairState):0);}
static bool live_range(uintptr_t base,const Obj &o,uintptr_t addr,size_t bytes,uintptr_t &lo,size_t &size){
 lo=base;size=o.size;
 if(o.split){
  auto *state=(PairState*)physical_base(base,o);
  unsigned part=addr>=base+o.split?1:0;
  if(!(state->live.load(std::memory_order_acquire)&(1u<<part)))return false;
  lo=part?base+o.split:base;size=part?o.size-o.split:o.first_size;
 }
 return addr>=lo && addr-lo<=size && bytes<=size-(addr-lo);
}
static void report_storage(){
 if(!region)return;
 shm_pool_stats_t pool{};insist(!shm_pool_stats(region,&pool));
 size_t requested=0,pairs=0;
 for(const auto &item:objects){requested+=item.second.size+(item.second.split?sizeof(PairState):0);pairs+=item.second.split!=0;}
 std::fprintf(stderr,"CAPCXL_TIGON_STORAGE {\"fused\":%s,\"pairs\":%zu,\"blocks\":%zu,\"directory_live\":%u,\"directory_capacity\":%u,\"heap_used_bytes\":%zu,\"reserved_header_directory_bytes\":%zu,\"requested_live_bytes\":%zu,\"map_value_bytes_lower_bound\":%zu}\n",fuse_objects?"true":"false",pairs,pool.block_count,pool.dir_used,pool.dir_capacity,pool.used_bytes,arena_bytes-pool.total_bytes,requested,objects.size()*sizeof(std::pair<const uintptr_t,Obj>));
}
static void invalidate_permissions(){insist(policy_version!=std::numeric_limits<uint64_t>::max());++policy_version;}
extern "C" {
void cxlalloc_init_backend(const char *b){insist(!strcmp(b,"mmap")||!strcmp(b,"shm"));}
void cxlalloc_set_log(const char*){}
void cxlalloc_init(const char*,size_t size,uint8_t,uint8_t,uint8_t pid,uint8_t hosts){
 insist(pid==0 && hosts==1);
 std::call_once(once,[&]{
  const char *b=getenv("CAPCXL_BACKEND"),*c=getenv("CAPCXL_APP_CHECK");insist(b&&c&&(!strcmp(b,"dax")||!strcmp(b,"dram"))&&(!strcmp(c,"0")||!strcmp(c,"1")));checking=c[0]=='1';
  if(const char *value=getenv("CAPCXL_PERM_CACHE_ENTRIES")){
   char *end=nullptr;unsigned long n=strtoul(value,&end,10);
   insist(value[0] && !*end && n<=65536 && (!n || !(n&(n-1))));cache_entries=(unsigned)n;
   cache_ways=cache_entries<8?cache_entries:8;
   cache_sets=cache_entries?cache_entries/cache_ways:0;
  }
  // Disable before fork can expose shared headers to a child. A parent-only
  // callback is too late if an earlier parent handler waits for child writes.
  insist(pthread_atfork(disable_cache_after_fork,disable_cache_after_fork,disable_cache_after_fork)==0);
  if(const char *f=getenv("CAPCXL_TIGON_FUSE_OBJECTS")){insist(!strcmp(f,"0")||!strcmp(f,"1"));fuse_objects=f[0]=='1';}
  if(const char *value=getenv("CAPCXL_ARENA_BYTES")){
   char *end=nullptr;errno=0;unsigned long long n=strtoull(value,&end,10);
   insist(!errno&&value[0]&&value[0]!='-'&&!*end&&n>=2ULL*1024*1024&&n<=32ULL*1024*1024*1024&&n%(2ULL*1024*1024)==0);
   size=size_t(n);
  }
  arena_bytes=size;
  bool dax=!strcmp(b,"dax");shm_region_open_opts_t opts{};opts.backend=dax?SHM_BACKEND_DAX:SHM_BACKEND_POSIX;opts.flags=SHM_OPEN_CREATE;opts.dir_capacity=1048576;opts.mode=0600;
  if(const char *d=getenv("CAPCXL_DIR_CAPACITY")){
   char *end=nullptr;unsigned long n=strtoul(d,&end,10);insist(d[0]&&!*end&&n&&n<=1048576);opts.dir_capacity=n;
  }
  const char *shm_name=getenv("CAPCXL_SHM_NAME");if(!shm_name)shm_name="/capcxl-tigon-suite";
  insist(shm_name[0]=='/' && shm_name[1] && !std::strchr(shm_name+1,'/') && std::strlen(shm_name)<64);
  insist(shm_region_open(dax?"/dev/dax0.0":shm_name,size,&opts,&region)==0);
  fprintf(stderr,"CAPCXL_TIGON_MAPPING backend=%s bytes=%zu base=%p\n",b,size,shm_region_base(region));atexit(report);
 });
}
bool cxlalloc_is_clean(void){return true;}
void cxlalloc_init_thread(size_t){}
void *cxlalloc_malloc(size_t size){
 insist(region && size);uint64_t id;shm_off_t off;
 insist(shm_alloc(region,size,nullptr,42,SHM_PERM_DEFAULT,0,&id,&off)==0);
 auto cap=shm_cap_derive(region,off,42,SHM_PERM_DEFAULT,SHM_PERM_READ|SHM_PERM_WRITE);
 void *p=shm_cap_deref(region,cap,SHM_PERM_WRITE);insist(p);
 std::unique_lock<std::shared_timed_mutex> g(mutex);objects[(uintptr_t)p]=Obj{id,size,cap};invalidate_permissions();return p;
}
bool capcxl_tigon_fuse_enabled(){return fuse_objects;}
void capcxl_tigon_alloc_pair(size_t first,size_t second,void **a,void **b){
 insist(region&&first&&second&&a&&b&&first<=SIZE_MAX-7);
 size_t split=(first+7)&~size_t(7);insist(second<=SIZE_MAX-sizeof(PairState) && split<=SIZE_MAX-sizeof(PairState)-second);
 size_t total=sizeof(PairState)+split+second;uint64_t id;shm_off_t off;
 insist(!shm_alloc(region,total,nullptr,42,SHM_PERM_DEFAULT,0,&id,&off));
 auto cap=shm_cap_derive(region,off,42,SHM_PERM_DEFAULT,SHM_PERM_READ|SHM_PERM_WRITE);
 auto *state=(PairState*)shm_cap_deref(region,cap,SHM_PERM_WRITE);insist(state);
 new(state) PairState{};state->live.store(3,std::memory_order_release);
 *a=(char*)state+sizeof(PairState);*b=(char*)*a+split;
 std::unique_lock<std::shared_timed_mutex> g(mutex);
 objects[(uintptr_t)*a]=Obj{id,split+second,cap,first,split};invalidate_permissions();
}
void cxlalloc_link(void*){}
void cxlalloc_unlink(void*){}
void cxlalloc_free(void *p){
 if(!p)return;std::unique_lock<std::shared_timed_mutex> g(mutex);
 auto i=objects.upper_bound((uintptr_t)p);insist(i!=objects.begin());--i;
 bool last=true;
 if(i->second.split){
  insist((uintptr_t)p==i->first || (uintptr_t)p==i->first+i->second.split);
  // Management retirement may proceed after payload rights are revoked.
  auto *state=(PairState*)shm_cap_deref(region,i->second.cap,0);insist(state);
  uint64_t bit=(uintptr_t)p==i->first?1:2;
  uint64_t old=state->live.fetch_and(~bit,std::memory_order_acq_rel);insist(old&bit);
  last=(old&~bit)==0;
 }else insist((uintptr_t)p==i->first);
 if(last){insist(!shm_free(region,i->second.id,42,SHM_PERM_DEFAULT));objects.erase(i);}
 invalidate_permissions();
}
void *cxlalloc_realloc(void *p,size_t size){if(!p)return cxlalloc_malloc(size);size_t old;{std::shared_lock<std::shared_timed_mutex> g(mutex);auto i=objects.find((uintptr_t)p);insist(i!=objects.end()&&!i->second.split);old=i->second.size;}void*q=cxlalloc_malloc(size);memcpy(q,p,old<size?old:size);cxlalloc_free(p);return q;}
void *cxlalloc_memalign(size_t size,size_t align){void*p=cxlalloc_malloc(size);insist((uintptr_t)p%align==0);return p;}
void *cxlalloc_get_root(size_t i){insist(i<64);std::shared_lock<std::shared_timed_mutex> g(mutex);return roots[i];}
void cxlalloc_set_root(size_t i,void*p){insist(i<64);std::unique_lock<std::shared_timed_mutex> g(mutex);roots[i]=p;}
void cxlalloc_close(void){std::unique_lock<std::shared_timed_mutex> g(mutex);invalidate_permissions();if(region){shm_region_close(region,false);region=nullptr;}objects.clear();}
bool cxlalloc_pointer_to_offset(const void*p,uint64_t*off){if(!region||!off)return false;uintptr_t base=(uintptr_t)shm_region_base(region),addr=(uintptr_t)p;if(addr<base || addr-base>=arena_bytes)return false;*off=addr-base;return true;}
void *cxlalloc_offset_to_pointer(uint64_t off){insist(region&&off<arena_bytes);return (char*)shm_region_base(region)+off;}
bool capcxl_tigon_permitted(const void *p,size_t bytes,unsigned perms){
 if(!checking)return true;
 if(!perms || (perms&~3u))return false;
 uintptr_t addr=(uintptr_t)p;std::shared_lock<std::shared_timed_mutex> g(mutex);
 if(!region)return false;
 unsigned entries=cache_process_local.load(std::memory_order_relaxed)?cache_entries:0;
 // A page selects at most eight candidates; the cached OBJECT bounds still
 // authorize the complete range. A page match alone never grants access.
 // Cross-page requests hash their starting page, then check the full object.
 unsigned set=entries?unsigned((addr>>12)&(cache_sets-1)):0;
 unsigned first=set*cache_ways,ways=entries?cache_ways:0;
 if(entries && permissions.empty()){
  permissions.resize(cache_entries);replacements.resize(cache_sets);
 }
 for(unsigned j=0;j<ways;++j){
  const auto &entry=permissions[first+j];
  if(entry.version==policy_version && addr>=entry.base && addr-entry.base<=entry.size &&
     bytes<=entry.size-(addr-entry.base) && (entry.rights&perms)==perms){++stats.hits;return true;}
 }
 ++stats.misses;
 auto i=objects.upper_bound(addr);if(i==objects.begin())return false;--i;
 if(shm_cap_deref(region,i->second.cap,perms)!=(void*)physical_base(i->first,i->second))return false;
 uintptr_t live_base;size_t live_size;
 if(!live_range(i->first,i->second,addr,bytes,live_base,live_size))return false;
 if(entries){
  PermissionEntry *target=nullptr;
  for(unsigned j=0;j<ways;++j)if(permissions[first+j].version==policy_version && permissions[first+j].base==live_base){target=&permissions[first+j];break;}
  if(target)target->rights|=perms; // Only union checks made under this same policy.
  else {
   auto &victim=replacements[set];
   auto &entry=permissions[first+victim];victim=(victim+1)%cache_ways;
   entry=PermissionEntry{live_base,live_size,policy_version,perms};
  }
 }
 return true;
}
void capcxl_tigon_set_perms(void *p,unsigned perms){
 insist(!(perms&~3u));std::unique_lock<std::shared_timed_mutex> g(mutex);
 auto i=objects.upper_bound((uintptr_t)p);insist(i!=objects.begin());--i;
 insist((uintptr_t)p==i->first || (i->second.split && (uintptr_t)p==i->first+i->second.split));
 // Trusted management changes payload rights, including restoring a revoked
 // write grant; payload checks never receive this administrative authority.
 insist(!shm_block_set_perms(region,i->second.cap.addr,42,SHM_PERM_DEFAULT|SHM_PERM_ADMIN,
                           perms|SHM_PERM_FREE|SHM_PERM_RESIZE));invalidate_permissions();
}
void capcxl_tigon_check(const void *p,size_t bytes,unsigned perms){
 if(perms==1){stats.reads++;stats.rbytes+=bytes;}else{stats.writes++;stats.wbytes+=bytes;}
 insist(capcxl_tigon_permitted(p,bytes,perms));
}
void* capcxl_tigon_memcpy(void *dst,const void *src,size_t bytes){
 uintptr_t base=region?(uintptr_t)shm_region_base(region):0;
 auto inside=[&](const void*p){return region && (uintptr_t)p>=base && (uintptr_t)p-base<arena_bytes;};
 if(inside(src))capcxl_tigon_check(src,bytes,1);
 if(inside(dst))capcxl_tigon_check(dst,bytes,2);
 return std::memcpy(dst,src,bytes);
}
void capcxl_tigon_authorize(const void *p,size_t bytes,unsigned perms){
 if(perms==1)stats.areads++;else stats.awrites++;
 capcxl_tigon_check(p,bytes,perms);
}

}
