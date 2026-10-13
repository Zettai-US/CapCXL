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
#include <pthread.h>
#include <shared_mutex>
#include <x86intrin.h>
struct Obj {uint64_t id;size_t size;shm_cap_t cap;};
static shm_region_t *region;
static std::once_flag once;
static std::map<uintptr_t,Obj> objects;
static std::shared_timed_mutex mutex;
static void *roots[64];
static bool checking;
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
static void disable_cache_after_fork(){/* deliberately unsafe: stale cross-process permissions */}
static std::atomic<uint64_t> read_calls{0},write_calls{0},read_bytes{0},write_bytes{0};
static std::atomic<uint64_t> auth_reads{0},auth_writes{0};
static void insist(bool b){if(!b){std::fputs("CAPCXL_TIGON_CHECK_FAILED\n",stderr);abort();}}
struct ThreadStats {uint64_t reads=0,writes=0,rbytes=0,wbytes=0,areads=0,awrites=0,hits=0,misses=0;~ThreadStats(){read_calls+=reads;write_calls+=writes;read_bytes+=rbytes;write_bytes+=wbytes;auth_reads+=areads;auth_writes+=awrites;permission_hits+=hits;permission_misses+=misses;}};
static thread_local ThreadStats stats;
static void report(){std::fprintf(stderr,"CAPCXL_TIGON {\"app_check\":%d,\"scc_reads\":%lu,\"scc_writes\":%lu,\"read_bytes\":%lu,\"write_bytes\":%lu,\"request_reads\":%lu,\"request_writes\":%lu,\"objects\":%zu,\"permission_cache_entries\":%u,\"permission_cache_ways\":%u,\"permission_cache_bytes_per_thread\":%zu,\"permission_policy_version\":%lu,\"permission_cache_hits\":%lu,\"permission_cache_misses\":%lu,\"permission_cache_process_local\":%s}\n",checking,read_calls.load(),write_calls.load(),read_bytes.load(),write_bytes.load(),auth_reads.load(),auth_writes.load(),objects.size(),cache_entries,cache_ways,cache_entries*sizeof(PermissionEntry)+cache_sets,policy_version,permission_hits.load(),permission_misses.load(),cache_process_local.load()?"true":"false");}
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
  bool dax=!strcmp(b,"dax");shm_region_open_opts_t opts{};opts.backend=dax?SHM_BACKEND_DAX:SHM_BACKEND_POSIX;opts.flags=SHM_OPEN_CREATE;opts.dir_capacity=1048576;opts.mode=0600;
  insist(shm_region_open(dax?"/dev/dax0.0":"/capcxl-tigon-suite",size,&opts,&region)==0);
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
void cxlalloc_link(void*){}
void cxlalloc_unlink(void*){}
void cxlalloc_free(void *p){if(!p)return;std::unique_lock<std::shared_timed_mutex> g(mutex);auto i=objects.find((uintptr_t)p);insist(i!=objects.end());insist(!shm_free(region,i->second.id,42,SHM_PERM_DEFAULT));objects.erase(i);invalidate_permissions();}
void *cxlalloc_realloc(void *p,size_t size){if(!p)return cxlalloc_malloc(size);size_t old;{std::shared_lock<std::shared_timed_mutex> g(mutex);auto i=objects.find((uintptr_t)p);insist(i!=objects.end());old=i->second.size;}void*q=cxlalloc_malloc(size);memcpy(q,p,old<size?old:size);cxlalloc_free(p);return q;}
void *cxlalloc_memalign(size_t size,size_t align){void*p=cxlalloc_malloc(size);insist((uintptr_t)p%align==0);return p;}
void *cxlalloc_get_root(size_t i){insist(i<64);std::shared_lock<std::shared_timed_mutex> g(mutex);return roots[i];}
void cxlalloc_set_root(size_t i,void*p){insist(i<64);std::unique_lock<std::shared_timed_mutex> g(mutex);roots[i]=p;}
void cxlalloc_close(void){std::unique_lock<std::shared_timed_mutex> g(mutex);invalidate_permissions();if(region){shm_region_close(region,false);region=nullptr;}objects.clear();}
bool cxlalloc_pointer_to_offset(const void*p,uint64_t*off){uintptr_t base=(uintptr_t)shm_region_base(region),addr=(uintptr_t)p;if(addr<base || addr-base>=1UL<<30)return false;*off=addr-base;return true;}
void *cxlalloc_offset_to_pointer(uint64_t off){insist(off<(1UL<<30));return (char*)shm_region_base(region)+off;}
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
 if(addr-i->first>i->second.size || bytes>i->second.size-(addr-i->first))return false;
 if(shm_cap_deref(region,i->second.cap,perms)!=(void*)i->first)return false;
 if(entries){
  PermissionEntry *target=nullptr;
  for(unsigned j=0;j<ways;++j)if(permissions[first+j].version==policy_version && permissions[first+j].base==i->first){target=&permissions[first+j];break;}
  if(target)target->rights|=perms; // Only union checks made under this same policy.
  else {
   auto &victim=replacements[set];
   auto &entry=permissions[first+victim];victim=(victim+1)%cache_ways;
   entry=PermissionEntry{i->first,i->second.size,policy_version,perms};
  }
 }
 return true;
}
void capcxl_tigon_set_perms(void *p,unsigned perms){
 insist(!(perms&~3u));std::unique_lock<std::shared_timed_mutex> g(mutex);
 auto i=objects.find((uintptr_t)p);insist(i!=objects.end());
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
 auto inside=[&](const void*p){return region && (uintptr_t)p>=base && (uintptr_t)p-base<(1UL<<30);};
 if(inside(src))capcxl_tigon_check(src,bytes,1);
 if(inside(dst))capcxl_tigon_check(dst,bytes,2);
 return std::memcpy(dst,src,bytes);
}
void capcxl_tigon_authorize(const void *p,size_t bytes,unsigned perms){
 if(perms==1)stats.areads++;else stats.awrites++;
 capcxl_tigon_check(p,bytes,perms);
}

}
