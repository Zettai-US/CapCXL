/* SPDX-License-Identifier: MIT. Actual Splash GET/INCR storage engine. */
#include "arena.h"
#include "copy.h"
#include "memcached_interceptor.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
void bs_pgas_rebase(pgas_context_t *);
static uint64_t rng(uint64_t *s){*s^=*s<<13;*s^=*s>>7;*s^=*s<<17;return *s;}
int main(int argc,char **argv){
 bs_require(argc==5,"arguments");unsigned keys=atoi(argv[2]),readpct=atoi(argv[3]),ops=atoi(argv[4]);bs_require(keys>=16&&keys<=4096&&readpct<=100&&ops>=100,"geometry");
 bs_open(keys*512UL+65536);pgas_context_t ctx;bs_require(!pgas_init(&ctx,argv[1]),"PGAS init");
 mc_interceptor_config_t cfg={0};cfg.enable_cxl_disaggregation=1;cfg.hash_table_size=keys*2;cfg.cxl_memory_size=bs_bytes();cfg.cxl_allocation_ratio=1;cfg.consistency_model=PGAS_CONSISTENCY_SEQ_CST;
 mc_interceptor_t *mc;bs_require(!mc_interceptor_init(&mc,&ctx,&cfg),"engine init");char (*names)[32]=calloc(keys,32);unsigned *locks=calloc(keys,sizeof(*locks));uint64_t *counts=calloc(keys,sizeof(*counts));
 for(unsigned k=0;k<keys;k++){
  locks[k]=bs_new_lock();snprintf(names[k],32,"key-%08u",k);
  /* Reserve enough original numeric storage; INCR never grows past it. */
  char value[32];snprintf(value,sizeof(value),"%020u",k);
  mc_request_t req={.op=MC_OP_SET,.key=names[k],.key_len=strlen(names[k]),.value=value,.value_len=20};mc_response_t resp;
  bs_require(!mc_handle_request(mc,&req,&resp)&&resp.success,"seed engine");
 }
 int role=bs_fork(readpct==100?1:3);bs_pgas_rebase(&ctx);uint64_t seed=9917+role,sum=0;
 bs_copy_profile("memcached-pgas");bs_barrier();bs_copy_reset();uint64_t start=bs_now();
 for(unsigned i=0;i<ops;i++){
  unsigned k=rng(&seed)%keys;int get=(i%100)<readpct;
  mc_request_t req={.op=get?MC_OP_GET:MC_OP_INCR,.key=names[k],.key_len=strlen(names[k]),.delta=0};mc_response_t resp;
  bs_lock(locks[k]);bs_require(!mc_handle_request(mc,&req,&resp)&&resp.success,"engine request");
  if(get){char text[32]={0};bs_require(resp.value_len<sizeof(text),"numeric length");memcpy(text,resp.value,resp.value_len);sum+=strtoull(text,NULL,10);free(resp.value);}else sum+=resp.cas_unique;
  bs_unlock(locks[k]);
 }
 bs_record(ops,bs_now()-start,sum);bs_copy_report("memcached-pgas",0,0);bs_barrier();
 for(unsigned r=0;r<2;r++){seed=9917+r;for(unsigned i=0;i<ops;i++){unsigned k=rng(&seed)%keys;if(i%100>=readpct)counts[k]++;}}
 for(unsigned k=0;k<keys;k++){mc_response_t resp={0};bs_require(!mc_item_fetch(mc,names[k],strlen(names[k]),&resp)&&resp.success,"final fetch");char text[32]={0};bs_require(resp.value_len<sizeof(text),"final numeric length");memcpy(text,resp.value,resp.value_len);bs_require(strtoull(text,NULL,10)==k+counts[k],"both-process increment total");free(resp.value);}
 char config[200];snprintf(config,sizeof(config),"{\"keys\":%u,\"read_pct\":%u,\"ops_per_process\":%u,\"write_operation\":\"INCR\",\"initial_value_bytes\":20}",keys,readpct,ops);
 bs_finish("memcached-pgas",config);mc_interceptor_finalize(mc);pgas_finalize(&ctx);return 0;
}
