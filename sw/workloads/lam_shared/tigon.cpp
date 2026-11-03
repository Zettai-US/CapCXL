/* SPDX-License-Identifier: MIT
 * Tigon's actual CCHashTable, YCSB schema and TwoPLHelper; two local processes.
 * Metadata/locks in shared DRAM; offset-pointer index and payload in the arena.
 * This is a storage/CC path benchmark, not full distributed TwoPLPasha.
 */
#include "arena.h"
#include <glog/logging.h>
#include <pthread.h>
#include <new>
#include <atomic>
#include <string>
#include <vector>
#include <cstdio>
#include <cstring>
#include "common/CCHashTable.h"
#include "benchmark/ycsb/Schema.h"
#include "protocol/TwoPL/TwoPLHelper.h"
namespace star {CXLMemory cxl_memory;}
extern "C" void *cxlalloc_malloc(size_t n){return bs_alloc(n,64);}
extern "C" void cxlalloc_free(void*){}
static uint64_t rng(uint64_t &s){s^=s<<13;s^=s>>7;s^=s<<17;return s;}
using Value=star::ycsb::ycsb::value;
static void fill(Value &v,uint64_t value){std::string s=std::to_string(value);v.Y_F01=s;v.Y_F02=s;v.Y_F03=s;v.Y_F04=s;v.Y_F05=s;v.Y_F06=s;v.Y_F07=s;v.Y_F08=s;v.Y_F09=s;v.Y_F10=s;}
static uint64_t verify(const Value &v){uint64_t n=strtoull(v.Y_F01.c_str(),nullptr,10);Value expected;fill(expected,n);bs_require(!memcmp(&expected,&v,sizeof(v)),"YCSB all ten fields");return n;}
int main(int argc,char **argv){
 bs_require(argc==4,"arguments");unsigned keys=atoi(argv[1]),readpct=atoi(argv[2]),ops=atoi(argv[3]);bs_require(keys>=16&&keys<=4096&&readpct<=100&&ops>=100,"geometry");
 const char *shadow_env=getenv("CAPCXL_TIGON_SHADOW_PCT");
 unsigned shadow_pct=shadow_env?atoi(shadow_env):0;
 bs_require((!shadow_env||!strcmp(shadow_env,"0")||!strcmp(shadow_env,"50")||!strcmp(shadow_env,"100"))&&
            (shadow_pct==0||shadow_pct==50||shadow_pct==100),"shadow percent");
 bs_open(keys*2048UL+65536);auto *table=new(bs_alloc(sizeof(star::CCHashTable),64)) star::CCHashTable(keys*2);size_t table_off=(char*)table-(char*)bs_base();
 auto *meta=(star::TwoPLMetadata*)bs_control_alloc(sizeof(star::TwoPLMetadata)*keys,64);
 auto *handles=(std::atomic<uint64_t>*)bs_control_alloc(sizeof(std::atomic<uint64_t>)*keys,64);
 size_t shadow_count=keys*shadow_pct/100,shadow_bytes=shadow_count*sizeof(Value);
 auto *shadow=shadow_count?(Value*)bs_control_alloc(shadow_bytes,64):nullptr;
 for(unsigned k=0;k<keys;k++){
  new(&meta[k]) star::TwoPLMetadata;pthread_spin_destroy(&meta[k].latch);bs_require(!pthread_spin_init(&meta[k].latch,PTHREAD_PROCESS_SHARED),"shared TwoPL latch");meta[k].is_valid=true;
  new(&handles[k]) std::atomic<uint64_t>((uintptr_t)&meta[k]);
  Value *v=new(bs_alloc(sizeof(Value),64)) Value;fill(*v,k);bs_require(table->insert(k,(char*)v),"Tigon insert");
  if(k<shadow_count)memcpy(&shadow[k],v,sizeof(Value));
 }
 int role=bs_fork(readpct==100?1:3);table=(star::CCHashTable*)((char*)bs_base()+table_off);uint64_t seed=9917+role,sum=0,attempts=0;
 bs_barrier();uint64_t start=bs_now();
 for(unsigned i=0;i<ops;i++){
  unsigned k=rng(seed)%keys;bool success=false,read=i%100<readpct;uint64_t tid=0;
  do{attempts++;tid=read?star::TwoPLHelper::read_lock(handles[k],success):star::TwoPLHelper::write_lock(handles[k],success);if(!success)sched_yield();}while(!success);
  void *row=table->search(k);bs_require(row!=nullptr,"Tigon index lookup");auto tuple=std::make_tuple(&handles[k],row);Value value;
  auto read_tuple=std::make_tuple(&handles[k],k<shadow_count?(void*)&shadow[k]:row);
  star::TwoPLHelper::read(read_tuple,&value,sizeof(value));
  uint64_t n=verify(value);sum+=n;
  if(read)star::TwoPLHelper::read_lock_release(handles[k]);
  else{fill(value,n+1);star::TwoPLHelper::update(tuple,&value,sizeof(value));
       if(k<shadow_count)memcpy(&shadow[k],&value,sizeof(value));
       star::TwoPLHelper::write_lock_release(handles[k],tid+1);}
 }
 bs_record(ops,bs_now()-start,sum);bs_barrier();std::vector<uint64_t> counts(keys);
 for(unsigned r=0;r<2;r++){seed=9917+r;for(unsigned i=0;i<ops;i++){unsigned k=rng(seed)%keys;if(i%100>=readpct)counts[k]++;}}
 for(unsigned k=0;k<keys;k++){auto *v=(Value*)table->search(k);bs_require(v&&verify(*v)==k+counts[k],"shared YCSB final state");
  if(k<shadow_count)bs_require(!memcmp(v,&shadow[k],sizeof(Value)),"shadow agrees with CXL");
  bs_require(!star::TwoPLHelper::is_read_locked(meta[k].tid)&&!star::TwoPLHelper::is_write_locked(meta[k].tid),"no row lock leak");}
 char config[250];snprintf(config,sizeof(config),"{\"keys\":%u,\"read_pct\":%u,\"ops_per_process\":%u,\"value_bytes\":%zu,\"shadow_pct\":%u,\"shadow_bytes\":%zu,\"protocol\":\"Tigon_CCHashTable_TwoPLHelper\"}",keys,readpct,ops,sizeof(Value),shadow_pct,shadow_bytes);
 bs_finish("tigon",config);return 0;
}
