#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#include <x86intrin.h>
#include "memcached_interceptor.h"
#include <pgas/pgas_capability.h>
#include <pgas/cxl_memory.h>
static void check(int b){if(!b){fprintf(stderr,"MEMCACHED_VALIDATION_FAILED\n");abort();}}
static uint64_t now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC_RAW,&t);return t.tv_sec*1000000000ULL+t.tv_nsec;}
static void pattern(char*p,size_t n,unsigned key,unsigned version){for(size_t i=0;i<n;i++)p[i]=(char)((key*19+version*31+i*7)%251);}
int main(int argc,char**argv){
 check(argc==7);unsigned keys=atoi(argv[2]),bytes=atoi(argv[3]),readpct=atoi(argv[4]),ops=atoi(argv[5]),reps=atoi(argv[6]);
 check(keys>=16&&keys<=16384&&bytes>=64&&bytes<=32768&&readpct<=100&&ops>=100&&ops<=65536&&reps>=1&&reps<=31);
 char **names=calloc(keys,sizeof(*names)),*value=malloc(bytes),*expected=malloc(bytes);unsigned*versions=calloc(keys,sizeof(*versions));
 for(unsigned k=0;k<keys;k++){names[k]=malloc(32);snprintf(names[k],32,"key-%08u",k);}
 for(unsigned rep=0;rep<reps;rep++)for(unsigned turn=0;turn<2;turn++){
  unsigned mode=(rep+turn)%2;pgas_context_t ctx;check(!pgas_init(&ctx,argv[1]));suite_cap_mode(mode);
  mc_interceptor_config_t cfg={0};cfg.enable_cxl_disaggregation=1;cfg.hash_table_size=keys*2;cfg.cxl_memory_size=1UL<<30;cfg.cxl_allocation_ratio=1;cfg.consistency_model=PGAS_CONSISTENCY_SEQ_CST;
  mc_interceptor_t *mc;check(!mc_interceptor_init(&mc,&ctx,&cfg));
  memset(versions,0,keys*sizeof(*versions));
  for(unsigned k=0;k<keys;k++){pattern(value,bytes,k,0);mc_request_t req={.op=MC_OP_SET,.key=names[k],.key_len=strlen(names[k]),.value=value,.value_len=bytes};mc_response_t resp;check(!mc_handle_request(mc,&req,&resp)&&resp.success);}
  // Cold start of the allocated payload range; includes allocator metadata.
  // Flush the populated span identically for both backends.
  char *base=(char*)ctx.nodes[0].cxl_base;size_t used=0;
  for(size_t b=0;b<mc->hash_table_size;b++)for(mc_hash_entry_t*e=mc->hash_table[b];e;e=e->next){
   mc_item_meta_t m;check(!pgas_get(&ctx,&m,e->meta_ptr,sizeof(m)));
   size_t end=m.data_ptr.offset+m.key_len+m.value_len;if(end>used)used=end;
  }
  for(size_t off=0;off<used;off+=64)_mm_clflush(base+off);_mm_mfence();
  uint64_t seed=9917,checksum=0,engine_ns=0,start=now();
  for(unsigned i=0;i<ops;i++){
   seed^=seed<<13;seed^=seed>>7;seed^=seed<<17;unsigned key=seed%keys;
   int get=(i%100)<readpct;mc_request_t req={.op=get?MC_OP_GET:MC_OP_SET,.key=names[key],.key_len=strlen(names[key]),.value=value,.value_len=bytes};mc_response_t resp;
   if(!get)pattern(value,bytes,key,++versions[key]);
   uint64_t opstart=now();int rc=mc_handle_request(mc,&req,&resp);engine_ns+=now()-opstart;
   check(!rc&&resp.success);
   if(get){pattern(expected,bytes,key,versions[key]);check(resp.value_len==bytes&&!memcmp(expected,resp.value,bytes));checksum+=((unsigned char*)resp.value)[0];free(resp.value);}
  }
  uint64_t wall_ns=now()-start,elapsed=engine_ns;
  // End-to-end content verification is also checked outside the timed loop.
  for(unsigned k=0;k<keys;k++){mc_response_t r={0};check(!mc_item_fetch(mc,names[k],strlen(names[k]),&r));pattern(expected,bytes,k,versions[k]);check(r.value_len==bytes&&!memcmp(expected,r.value,bytes));free(r.value);}
  printf("RESULT {\"family\":\"splash-memcached-pgas\",\"keys\":%u,\"value_bytes\":%u,\"read_pct\":%u,\"operations\":%u,\"rep\":%u,\"app_check\":%u,\"ns\":%lu,\"wall_ns\":%lu,\"checksum\":%lu,\"checked_calls\":%lu,\"verified\":true}\n",keys,bytes,readpct,ops,rep,mode,elapsed,wall_ns,checksum,suite_cap_calls());fflush(stdout);
  mc_interceptor_finalize(mc);pgas_finalize(&ctx);
 }
 return 0;
}
