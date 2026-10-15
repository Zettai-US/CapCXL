// Same-host multiprocess shared-object cache. POSIX runs are correctness/proxy
// runs, never CXL performance. --dax overwrites the explicitly assigned extent;
// run only after native acceptance, exclusive ownership and run_guarded.py.
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <sys/wait.h>
#include <fcntl.h>
#include <unistd.h>
#include <pthread.h>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cerrno>
#include <ctime>
#include <new>
#include <limits>
#include <initializer_list>
#ifndef CAPCXL_PAYLOAD_BYTES
#define CAPCXL_PAYLOAD_BYTES 1024
#endif
// A larger payload is a larger independently protected object, not permission
// sharing between unrelated keys. The default preserves the 1 KiB baseline.
static constexpr size_t PAYLOAD=CAPCXL_PAYLOAD_BYTES, WORDS=PAYLOAD/8, PAGE=4096, SCRATCH_RESERVE=65536;
static_assert(PAYLOAD>=1024 && PAYLOAD<=65536 && PAYLOAD%64==0,"payload layout");
static void must(bool b,const char* what){if(!b){perror(what);abort();}}
struct alignas(64) Record {
  pthread_mutex_t lock; uint64_t version; uint32_t rights; uint32_t reserved;
  alignas(64) uint64_t data[WORDS];
};
struct alignas(64) Entry {uint64_t key,version; uint64_t data[WORDS];};
struct alignas(64) Stats {uint64_t reads,writes,hits,fills,checksum,ns,tier_ops;};
struct Control {pthread_barrier_t barrier;Stats stats[8];};
static_assert(sizeof(Control)<=PAGE,"control page");
static_assert(sizeof(Record)==PAYLOAD+64 && sizeof(Entry)==PAYLOAD+64,"accounted layout");
struct Arena {Record* canonical;Record* hot;size_t hot_slots;bool compact;size_t objects;
  Record& get(size_t key){
    must(key<objects,"object bounds");
    return key<hot_slots?hot[key]:canonical[key-(compact?hot_slots:0)];
  }
};
static size_t round_to(size_t n,size_t alignment){return (n+alignment-1)&~(alignment-1);}
static size_t device_attribute(int fd,const char* name){
  struct stat st;must(!fstat(fd,&st)&&S_ISCHR(st.st_mode),"DAX character device");
  char path[128];snprintf(path,sizeof(path),"/sys/dev/char/%u:%u/%s",major(st.st_rdev),minor(st.st_rdev),name);
  FILE* f=fopen(path,"r");must(f,"DAX attribute");unsigned long long value=0;
  must(fscanf(f,"%llu",&value)==1,"DAX attribute value");fclose(f);return size_t(value);
}
static uint64_t pattern(size_t key,uint64_t ver,size_t w){
  return (uint64_t(key)*0x9e3779b97f4a7c15ULL)^(ver*0xd6e8feb86659fd93ULL)^(w*0x94d049bb133111ebULL);
}
static uint64_t now(){timespec t;must(!clock_gettime(CLOCK_MONOTONIC,&t),"clock");return uint64_t(t.tv_sec)*1000000000+t.tv_nsec;}
static void barrier(Control* c){int r=pthread_barrier_wait(&c->barrier);must(r==0||r==PTHREAD_BARRIER_SERIAL_THREAD,"barrier");}
static void fill(Record& r,size_t key){for(size_t w=0;w<WORDS;w++)r.data[w]=pattern(key,r.version,w);}
static uint64_t rng(uint64_t& s){s^=s<<13;s^=s>>7;s^=s<<17;return s;}
static bool access_record(Arena& arena,size_t key,bool write,Entry* cache,size_t slots,Stats& s){
  Record& r=arena.get(key);must(!pthread_mutex_lock(&r.lock),"lock");
  unsigned need=write?2:1;
  if((r.rights&need)!=need){pthread_mutex_unlock(&r.lock);return false;}
  if(key<arena.hot_slots)++s.tier_ops;
  Entry* e=slots?&cache[key%slots]:nullptr;
  if(write){
    must(r.version!=UINT64_MAX,"version overflow");++r.version;fill(r,key);++s.writes;
    if(e){e->key=key;e->version=r.version;memcpy(e->data,r.data,PAYLOAD);}
  }else{
    const uint64_t* data=r.data;
    if(e){
#ifdef CAPCXL_TEST_STALE_VERSION
      if(e->key==key){++s.hits;}
#else
      if(e->key==key&&e->version==r.version){++s.hits;}
#endif
      else{e->key=key;e->version=r.version;memcpy(e->data,r.data,PAYLOAD);++s.fills;}
      data=e->data;
    }
    uint64_t sum=0;
    for(size_t w=0;w<WORDS;w++){must(data[w]==pattern(key,r.version,w),"stale or torn payload");sum+=data[w];}
    s.checksum+=sum;++s.reads;
  }
  must(!pthread_mutex_unlock(&r.lock),"unlock");return true;
}
static uint64_t number(const char* s){char* e=nullptr;errno=0;unsigned long long n=strtoull(s,&e,10);must(!errno&&s[0]&&s[0]!='-'&&!*e,"integer argument");return n;}
int main(int argc,char** argv){
  size_t objects=4096,processes=2,ops=20000,percent=0,read_pct=95,hot_pct=0;
  const char* device=nullptr;const char* placement="cache";const char* layout="reserved";size_t offset=0;
  for(int a=1;a<argc;a+=2){
    must(a+1<argc,"argument pair");
    if(!strcmp(argv[a],"--dax")){device=argv[a+1];continue;}
    if(!strcmp(argv[a],"--placement")){placement=argv[a+1];must(!strcmp(placement,"cache")||!strcmp(placement,"tier"),"placement mode");continue;}
    if(!strcmp(argv[a],"--canonical-layout")){layout=argv[a+1];must(!strcmp(layout,"reserved")||!strcmp(layout,"compact"),"canonical layout");continue;}
    size_t n=number(argv[a+1]);
    if(!strcmp(argv[a],"--objects"))objects=n;
    else if(!strcmp(argv[a],"--processes"))processes=n;
    else if(!strcmp(argv[a],"--operations"))ops=n;
    else if(!strcmp(argv[a],"--dram-percent"))percent=n;
    else if(!strcmp(argv[a],"--read-percent"))read_pct=n;
    else if(!strcmp(argv[a],"--hot-percent"))hot_pct=n;
    else if(!strcmp(argv[a],"--offset"))offset=n;
    else must(false,"unknown argument");
  }
  must(objects>=256&&objects<=67108864&&processes>=1&&processes<=8&&ops>=1&&ops<=100000000&&percent<=50&&read_pct<=100&&hot_pct<=100,"argument bounds");
  must(offset%(2*1024*1024)==0&&offset<=size_t(INT64_MAX)-objects*sizeof(Record),"DAX offset alignment/range");
  // Data-structure budget: page-rounded private caches OR shared hot tier,
  // plus one shared control page and per-participant scratch reserve.
  // Runtime/stack/page-table RSS is not claimed to fit this payload budget.
  size_t budget=objects*PAYLOAD*percent/100;
  // Reserve 64 KiB per participant, including the parent, for algorithm stack
  // and transient metadata. Compiler stack-usage evidence bounds actual use.
  size_t control_bytes=PAGE+(processes+1)*SCRATCH_RESERVE;
  bool tier=!strcmp(placement,"tier");
  bool compact=!strcmp(layout,"compact");
  must(!compact||tier,"compact layout requires authoritative shared tier");
  size_t hot_bytes=tier&&budget>control_bytes?((budget-control_bytes)/PAGE)*PAGE:0;
  size_t hot_slots=hot_bytes/sizeof(Record);
  if(!hot_slots)hot_bytes=0;
  size_t cache_bytes=!tier&&budget>control_bytes?((budget-control_bytes)/processes/PAGE)*PAGE:0;
  size_t slots=cache_bytes/sizeof(Entry);
  if(!slots)cache_bytes=0;
  size_t used=control_bytes+processes*cache_bytes+hot_bytes;
  must(percent==0 || used<=budget,"aggregate DRAM budget");
  int fd=device?open(device,O_RDWR|O_CLOEXEC):memfd_create("capcxl-hybrid-canonical",MFD_CLOEXEC);
  must(fd>=0,"canonical open");
  // Compact placement reserves only cold records in canonical memory. IDs are
  // unchanged: subtract hot_slots when resolving a cold ID, in every process.
  // Device-DAX requires both offset and extent aligned to its mapping granule.
  size_t canonical_objects=objects-(compact?hot_slots:0);
  size_t alignment=device?device_attribute(fd,"align"):PAGE;
  must(alignment>=PAGE && !(alignment&(alignment-1)) && offset%alignment==0,"mapping alignment");
  size_t bytes=round_to(canonical_objects*sizeof(Record),alignment);
  if(device){size_t capacity=device_attribute(fd,"size");must(offset<=capacity && bytes<=capacity-offset,"DAX capacity");}
  if(!device)must(!ftruncate(fd,off_t(offset+bytes)),"canonical size");
  Record* records=(Record*)mmap(nullptr,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,off_t(offset));
  must(records!=MAP_FAILED,"canonical mmap");
  int hot_fd=-1;Record* shared_hot=nullptr;
  if(hot_bytes){
    hot_fd=memfd_create("capcxl-shared-hot-tier",MFD_CLOEXEC);must(hot_fd>=0,"hot tier fd");
    must(!ftruncate(hot_fd,off_t(hot_bytes)),"hot tier size");
    shared_hot=(Record*)mmap(nullptr,hot_bytes,PROT_READ|PROT_WRITE,MAP_SHARED,hot_fd,0);must(shared_hot!=MAP_FAILED,"hot tier mmap");
  }
  Arena parent_arena{records,shared_hot,hot_slots,compact,objects};
  Control* control=(Control*)mmap(nullptr,PAGE,PROT_READ|PROT_WRITE,MAP_SHARED|MAP_ANONYMOUS,-1,0);
  must(control!=MAP_FAILED,"control mmap");new(control)Control{};
  pthread_barrierattr_t ba;must(!pthread_barrierattr_init(&ba),"barrier attr");
  must(!pthread_barrierattr_setpshared(&ba,PTHREAD_PROCESS_SHARED),"shared barrier");
  must(!pthread_barrier_init(&control->barrier,&ba,unsigned(processes+1)),"barrier init");pthread_barrierattr_destroy(&ba);
  pthread_mutexattr_t ma;must(!pthread_mutexattr_init(&ma),"mutex attr");
  must(!pthread_mutexattr_setpshared(&ma,PTHREAD_PROCESS_SHARED),"shared mutex");
  for(size_t k=0;k<objects;k++){
    Record& r=parent_arena.get(k);new(&r)Record{};must(!pthread_mutex_init(&r.lock,&ma),"mutex init");r.rights=3;fill(r,k);
  }
  pthread_mutexattr_destroy(&ma);
  for(size_t p=0;p<processes;p++){
    pid_t pid=fork();must(pid>=0,"fork");
    if(pid)continue;
    // Map while the inherited view still exists: every child uses a different
    // virtual address, while object IDs and file offsets remain identical.
    Record* local=(Record*)mmap(nullptr,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,off_t(offset));
    must(local!=MAP_FAILED&&local!=records,"independent child mapping");munmap(records,bytes);
    Record* local_hot=nullptr;
    if(hot_bytes){
      local_hot=(Record*)mmap(nullptr,hot_bytes,PROT_READ|PROT_WRITE,MAP_SHARED,hot_fd,0);
      must(local_hot!=MAP_FAILED&&local_hot!=shared_hot,"independent shared hot mapping");munmap(shared_hot,hot_bytes);
    }
    Arena arena{local,local_hot,hot_slots,compact,objects};
    Entry* cache=nullptr;
    if(cache_bytes){cache=(Entry*)mmap(nullptr,cache_bytes,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);must(cache!=MAP_FAILED,"private cache");for(size_t j=0;j<slots;j++)new(&cache[j])Entry{UINT64_MAX,0,{}};}
    Stats& s=control->stats[p];Stats scratch{};
    // Exercise independent rights and stale-copy checks in both the hot and
    // cold domains, including the final logical object after compaction.
    for(size_t key: {size_t(0),objects-1}){
      must(access_record(arena,key,false,cache,slots,scratch),"initial warm copy");barrier(control);
      if(p==0)must(access_record(arena,key,true,cache,slots,scratch),"shared update");
      barrier(control);
      must(access_record(arena,key,false,cache,slots,scratch),"cross-process stale-copy test");barrier(control);
      if(p==0){must(!pthread_mutex_lock(&arena.get(key).lock),"revoke lock");arena.get(key).rights=0;pthread_mutex_unlock(&arena.get(key).lock);}barrier(control);
      must(!access_record(arena,key,false,cache,slots,scratch),"revoked read must fail");
      must(!access_record(arena,key,true,cache,slots,scratch),"revoked write must fail");barrier(control);
      barrier(control); // Parent restores rights, payload and version.
    }
    // Reset must not make an old private cache entry valid through ABA.
    for(size_t j=0;j<slots;j++)cache[j].key=UINT64_MAX;
    barrier(control);
    uint64_t seed=0x123456780ULL+p+1,start=now();
    for(size_t i=0;i<ops;i++){
      bool hot=rng(seed)%100<hot_pct;
      size_t key=rng(seed)%(hot?objects/16:objects);
      bool write=rng(seed)%100>=read_pct;
      must(access_record(arena,key,write,cache,slots,s),"benchmark access");
    }
    s.ns=now()-start;barrier(control);
    if(cache)munmap(cache,cache_bytes);
    if(local_hot){munmap(local_hot,hot_bytes);close(hot_fd);}
    munmap(local,bytes);close(fd);_exit(0);
  }
  for(size_t key: {size_t(0),objects-1}){
    for(int phase=0;phase<5;phase++)barrier(control);
    Record& r=parent_arena.get(key);
    must(!pthread_mutex_lock(&r.lock),"reset lock");r.rights=3;r.version=0;fill(r,key);pthread_mutex_unlock(&r.lock);
    barrier(control);
  }
  barrier(control);uint64_t start=now();barrier(control);uint64_t elapsed=now()-start;
  for(size_t p=0;p<processes;p++){int status;must(waitpid(-1,&status,0)>0&&WIFEXITED(status)&&WEXITSTATUS(status)==0,"child completion");}
  Stats totals{};uint64_t versions=0,max_ns=0;
  for(size_t p=0;p<processes;p++){
    const Stats& s=control->stats[p];totals.tier_ops+=s.tier_ops;totals.reads+=s.reads;totals.writes+=s.writes;totals.hits+=s.hits;totals.fills+=s.fills;totals.checksum+=s.checksum;if(s.ns>max_ns)max_ns=s.ns;
  }
  for(size_t k=0;k<objects;k++){
    Record& r=parent_arena.get(k);versions+=r.version;
    for(size_t w=0;w<WORDS;w++)must(r.data[w]==pattern(k,r.version,w),"final payload oracle");
    must(!pthread_mutex_destroy(&r.lock),"mutex destroy");
  }
  must(totals.reads+totals.writes==processes*ops&&versions==totals.writes,"lost update oracle");
  printf("{\"canonical_layout\":\"%s\",\"canonical_objects\":%zu,\"canonical_alignment\":%zu,\"logical_payload_bytes\":%zu,\"record_metadata_bytes\":%zu,\"total_reserved_bytes\":%zu,\"capacity_overhead_bytes\":%zu,",layout,canonical_objects,alignment,objects*PAYLOAD,objects*(sizeof(Record)-PAYLOAD),bytes+used,bytes+used-objects*PAYLOAD);
  printf("\"placement\":\"%s\",\"shared_hot_objects\":%zu,\"shared_hot_mapped_bytes\":%zu,\"tier_operations\":%lu,\"control_scratch_budget_bytes\":%zu,\"initial_placement_timed\":false,",placement,hot_slots,hot_bytes,totals.tier_ops,control_bytes);
  printf("\"passed\":true,\"hardware\":%s,\"canonical_backend\":\"%s\",\"objects\":%zu,\"processes\":%zu,\"operations_per_process\":%zu,\"payload_bytes_per_object\":%zu,\"record_bytes\":%zu,\"cache_entry_bytes\":%zu,\"canonical_mapped_bytes\":%zu,\"dram_percent\":%zu,\"dram_budget_bytes\":%zu,\"aggregate_dram_bytes\":%zu,\"cache_slots_per_process\":%zu,\"cache_mapped_bytes_per_process\":%zu,\"read_percent\":%zu,\"hot_percent\":%zu,\"reads\":%lu,\"writes\":%lu,\"cache_hits\":%lu,\"payload_fills\":%lu,\"version_sum\":%lu,\"checksum\":%lu,\"max_worker_ns\":%lu,\"parent_wait_ns\":%lu,\"cross_process_oracle\":true,\"independent_mappings\":true,\"cold_start\":true}\n",device?"true":"false",device?"dax":"local-posix-dram",objects,processes,ops,PAYLOAD,sizeof(Record),sizeof(Entry),bytes,percent,budget,used,slots,cache_bytes,read_pct,hot_pct,totals.reads,totals.writes,totals.hits,totals.fills,versions,totals.checksum,max_ns,elapsed);
  if(shared_hot){munmap(shared_hot,hot_bytes);close(hot_fd);}
  pthread_barrier_destroy(&control->barrier);munmap(control,PAGE);munmap(records,bytes);close(fd);
}
