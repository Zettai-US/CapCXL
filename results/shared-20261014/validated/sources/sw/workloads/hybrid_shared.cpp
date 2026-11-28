// Same-host multiprocess shared-object cache. POSIX runs are correctness/proxy
// runs, never CXL performance. --dax overwrites the explicitly assigned extent;
// run only after native acceptance, exclusive ownership and run_guarded.py.
#include <sys/mman.h>
#include <sys/stat.h>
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
static constexpr size_t WORDS=128, PAYLOAD=WORDS*8, PAGE=4096, SCRATCH_RESERVE=65536;
static void must(bool b,const char* what){if(!b){perror(what);abort();}}
struct alignas(64) Record {
  pthread_mutex_t lock; uint64_t version; uint32_t rights; uint32_t reserved;
  alignas(64) uint64_t data[WORDS];
};
struct alignas(64) Entry {uint64_t key,version; uint64_t data[WORDS];};
struct alignas(64) Stats {uint64_t reads,writes,hits,fills,checksum,ns;};
struct Control {pthread_barrier_t barrier;Stats stats[8];};
static_assert(sizeof(Control)<=PAGE,"control page");
static_assert(sizeof(Record)==1088 && sizeof(Entry)==1088,"accounted layout");
static size_t round_page(size_t n){return (n+PAGE-1)&~(PAGE-1);}
static uint64_t pattern(size_t key,uint64_t ver,size_t w){
  return (uint64_t(key)*0x9e3779b97f4a7c15ULL)^(ver*0xd6e8feb86659fd93ULL)^(w*0x94d049bb133111ebULL);
}
static uint64_t now(){timespec t;must(!clock_gettime(CLOCK_MONOTONIC,&t),"clock");return uint64_t(t.tv_sec)*1000000000+t.tv_nsec;}
static void barrier(Control* c){int r=pthread_barrier_wait(&c->barrier);must(r==0||r==PTHREAD_BARRIER_SERIAL_THREAD,"barrier");}
static void fill(Record& r,size_t key){for(size_t w=0;w<WORDS;w++)r.data[w]=pattern(key,r.version,w);}
static uint64_t rng(uint64_t& s){s^=s<<13;s^=s>>7;s^=s<<17;return s;}
static bool access_record(Record* records,size_t key,bool write,Entry* cache,size_t slots,Stats& s){
  Record& r=records[key];must(!pthread_mutex_lock(&r.lock),"lock");
  unsigned need=write?2:1;
  if((r.rights&need)!=need){pthread_mutex_unlock(&r.lock);return false;}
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
  const char* device=nullptr;size_t offset=0;
  for(int a=1;a<argc;a+=2){
    must(a+1<argc,"argument pair");
    if(!strcmp(argv[a],"--dax")){device=argv[a+1];continue;}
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
  must(objects>=256&&objects<=1048576&&processes>=1&&processes<=8&&ops>=1&&ops<=100000000&&percent<=50&&read_pct<=100&&hot_pct<=100,"argument bounds");
  must(offset%(2*1024*1024)==0&&offset<=size_t(INT64_MAX)-objects*sizeof(Record),"DAX offset alignment/range");
  // Data-structure budget: page-rounded caches + one shared control page.
  // Runtime/stack/page-table RSS is not claimed to fit this payload budget.
  size_t budget=objects*PAYLOAD*percent/100;
  // Reserve 64 KiB per participant, including the parent, for algorithm stack
  // and transient metadata. Compiler stack-usage evidence bounds actual use.
  size_t control_bytes=PAGE+(processes+1)*SCRATCH_RESERVE;
  size_t cache_bytes=budget>control_bytes?((budget-control_bytes)/processes/PAGE)*PAGE:0;
  size_t slots=cache_bytes/sizeof(Entry);
  if(!slots)cache_bytes=0;
  size_t used=control_bytes+processes*cache_bytes;
  must(percent==0 || used<=budget,"aggregate DRAM budget");
  int fd=device?open(device,O_RDWR|O_CLOEXEC):memfd_create("capcxl-hybrid-canonical",MFD_CLOEXEC);
  must(fd>=0,"canonical open");
  size_t bytes=round_page(objects*sizeof(Record));
  if(!device)must(!ftruncate(fd,off_t(offset+bytes)),"canonical size");
  Record* records=(Record*)mmap(nullptr,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,off_t(offset));
  must(records!=MAP_FAILED,"canonical mmap");
  Control* control=(Control*)mmap(nullptr,PAGE,PROT_READ|PROT_WRITE,MAP_SHARED|MAP_ANONYMOUS,-1,0);
  must(control!=MAP_FAILED,"control mmap");new(control)Control{};
  pthread_barrierattr_t ba;must(!pthread_barrierattr_init(&ba),"barrier attr");
  must(!pthread_barrierattr_setpshared(&ba,PTHREAD_PROCESS_SHARED),"shared barrier");
  must(!pthread_barrier_init(&control->barrier,&ba,unsigned(processes+1)),"barrier init");pthread_barrierattr_destroy(&ba);
  pthread_mutexattr_t ma;must(!pthread_mutexattr_init(&ma),"mutex attr");
  must(!pthread_mutexattr_setpshared(&ma,PTHREAD_PROCESS_SHARED),"shared mutex");
  for(size_t k=0;k<objects;k++){
    new(&records[k])Record{};must(!pthread_mutex_init(&records[k].lock,&ma),"mutex init");records[k].rights=3;fill(records[k],k);
  }
  pthread_mutexattr_destroy(&ma);
  for(size_t p=0;p<processes;p++){
    pid_t pid=fork();must(pid>=0,"fork");
    if(pid)continue;
    // Map while the inherited view still exists: every child uses a different
    // virtual address, while object IDs and file offsets remain identical.
    Record* local=(Record*)mmap(nullptr,bytes,PROT_READ|PROT_WRITE,MAP_SHARED,fd,off_t(offset));
    must(local!=MAP_FAILED&&local!=records,"independent child mapping");munmap(records,bytes);
    Entry* cache=nullptr;
    if(cache_bytes){cache=(Entry*)mmap(nullptr,cache_bytes,PROT_READ|PROT_WRITE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);must(cache!=MAP_FAILED,"private cache");for(size_t j=0;j<slots;j++)new(&cache[j])Entry{UINT64_MAX,0,{}};}
    Stats& s=control->stats[p];Stats scratch{};
    must(access_record(local,0,false,cache,slots,scratch),"initial warm copy");barrier(control);
    if(p==0)must(access_record(local,0,true,cache,slots,scratch),"shared update");
    barrier(control);
    must(access_record(local,0,false,cache,slots,scratch),"cross-process stale-copy test");barrier(control);
    if(p==0){must(!pthread_mutex_lock(&local[0].lock),"revoke lock");local[0].rights=0;pthread_mutex_unlock(&local[0].lock);}barrier(control);
    must(!access_record(local,0,false,cache,slots,scratch),"revoked read must fail");
    must(!access_record(local,0,true,cache,slots,scratch),"revoked write must fail");barrier(control);
    // Parent restores rights, payload and version; invalidate all private
    // entries before the timed cold-start phase so reset cannot create ABA.
    barrier(control);
    for(size_t j=0;j<slots;j++)cache[j].key=UINT64_MAX;
    barrier(control);
    uint64_t seed=0x123456780ULL+p+1,start=now();
    for(size_t i=0;i<ops;i++){
      bool hot=rng(seed)%100<hot_pct;
      size_t key=rng(seed)%(hot?objects/16:objects);
      bool write=rng(seed)%100>=read_pct;
      must(access_record(local,key,write,cache,slots,s),"benchmark access");
    }
    s.ns=now()-start;barrier(control);
    if(cache)munmap(cache,cache_bytes);
    munmap(local,bytes);close(fd);_exit(0);
  }
  for(int phase=0;phase<5;phase++)barrier(control);
  must(!pthread_mutex_lock(&records[0].lock),"reset lock");records[0].rights=3;records[0].version=0;fill(records[0],0);pthread_mutex_unlock(&records[0].lock);
  barrier(control);barrier(control);uint64_t start=now();barrier(control);uint64_t elapsed=now()-start;
  for(size_t p=0;p<processes;p++){int status;must(waitpid(-1,&status,0)>0&&WIFEXITED(status)&&WEXITSTATUS(status)==0,"child completion");}
  Stats totals{};uint64_t versions=0,max_ns=0;
  for(size_t p=0;p<processes;p++){
    const Stats& s=control->stats[p];totals.reads+=s.reads;totals.writes+=s.writes;totals.hits+=s.hits;totals.fills+=s.fills;totals.checksum+=s.checksum;if(s.ns>max_ns)max_ns=s.ns;
  }
  for(size_t k=0;k<objects;k++){
    versions+=records[k].version;
    for(size_t w=0;w<WORDS;w++)must(records[k].data[w]==pattern(k,records[k].version,w),"final payload oracle");
    must(!pthread_mutex_destroy(&records[k].lock),"mutex destroy");
  }
  must(totals.reads+totals.writes==processes*ops&&versions==totals.writes,"lost update oracle");
  printf("{\"passed\":true,\"hardware\":%s,\"canonical_backend\":\"%s\",\"objects\":%zu,\"processes\":%zu,\"operations_per_process\":%zu,\"payload_bytes_per_object\":%zu,\"record_bytes\":%zu,\"cache_entry_bytes\":%zu,\"canonical_mapped_bytes\":%zu,\"dram_percent\":%zu,\"dram_budget_bytes\":%zu,\"aggregate_cache_and_control_bytes\":%zu,\"cache_slots_per_process\":%zu,\"cache_mapped_bytes_per_process\":%zu,\"read_percent\":%zu,\"hot_percent\":%zu,\"reads\":%lu,\"writes\":%lu,\"cache_hits\":%lu,\"payload_fills\":%lu,\"version_sum\":%lu,\"checksum\":%lu,\"max_worker_ns\":%lu,\"parent_wait_ns\":%lu,\"cross_process_oracle\":true,\"independent_mappings\":true,\"cold_start\":true}\n",device?"true":"false",device?"dax":"local-posix-dram",objects,processes,ops,PAYLOAD,sizeof(Record),sizeof(Entry),bytes,percent,budget,used,slots,cache_bytes,read_pct,hot_pct,totals.reads,totals.writes,totals.hits,totals.fills,versions,totals.checksum,max_ns,elapsed);
  pthread_barrier_destroy(&control->barrier);munmap(control,PAGE);munmap(records,bytes);close(fd);
}
