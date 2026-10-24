/* SPDX-License-Identifier: MIT */
#include "arena.h"
#include "copy.h"
#include "memcached_interceptor.h"
#include <pgas/pgas_capability.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
int main(int argc,char **argv){
 bs_require(argc==2&&!strcmp(getenv("CAPCXL_BENCH_BACKEND"),"dram"),"DRAM-only Memcached control");
 bs_open(65536);bs_copy_profile("memcached-pgas");pgas_context_t ctx;bs_require(!pgas_init(&ctx,argv[1]),"init");
 mc_interceptor_config_t cfg={.enable_cxl_disaggregation=1,.hash_table_size=16};mc_interceptor_t *mc;
 bs_require(!mc_interceptor_init(&mc,&ctx,&cfg),"mc init");
 for(unsigned i=0;i<2;i++){
  char key[32],value[]="00000000000000000007";snprintf(key,sizeof(key),"guard-key-%u",i);size_t len=strlen(key);
  mc_request_t request={.op=MC_OP_SET,.key=key,.key_len=len,.value=value,.value_len=20};mc_response_t response={0};
  bs_require(!mc_handle_request(mc,&request,&response)&&response.success,"seed");
  bs_require(!mc_item_fetch(mc,key,len,&response)&&response.success&&response.value_len==20&&!memcmp(response.value,value,20),"GET bytes");free(response.value);
  uint64_t hash=mc_hash_key(key,len);mc_hash_entry_t *entry=mc->hash_table[hash%mc->hash_table_size];while(entry&&entry->key_hash!=hash)entry=entry->next;bs_require(entry!=NULL,"entry");mc_item_meta_t meta;
  bs_require(!pgas_get(&ctx,&meta,entry->meta_ptr,sizeof(meta)),"meta");
  unsigned char *raw=pgas_local_ptr(&ctx,meta.data_ptr);bs_require(raw!=NULL,"DRAM verifier address");
  uint32_t id=i?meta.data_ptr.flags:entry->meta_ptr.flags;uint64_t result=0;
  suite_cap_restrict(id,0);memset(&response,0,sizeof(response));
  bs_require(mc_item_fetch(mc,key,len,&response)==-1&&!response.success&&!response.value,"denied GET fails closed");
  bs_require(mc_item_incr_decr(mc,key,len,1,true,&result)==-1,"denied INCR fails closed");
  /* Test-only raw DRAM oracle; never issue a denied native CXL access. */
  bs_require(!memcmp(raw+len,value,20),"denials preserve value");
 }
 printf("MEMCACHED_CONTROL_RESULT {\"passed\":true,\"variant\":%d,\"denial_cases\":4,\"native_cxl_hardware\":false}\n",bs_opt_mode());
 mc_interceptor_finalize(mc);pgas_finalize(&ctx);
}
