/* SPDX-License-Identifier: MIT */
#include "arena.h"
#include "copy.h"
#include <pgas/pgas.h>
#include <pgas/pgas_capability.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
int main(int argc,char **argv){
 bs_require(argc==2&&!strcmp(getenv("CAPCXL_BENCH_BACKEND"),"dram"),"DRAM-only permission control");
 bs_open(65536);pgas_context_t ctx;bs_require(!pgas_init(&ctx,argv[1]),"init");
 pgas_ptr_t p=pgas_alloc(&ctx,64,PGAS_AFFINITY_LOCAL);unsigned char src[64],dst[64];memset(src,0x51,64);
 bs_require(!pgas_put(&ctx,p,src,64)&&!pgas_get(&ctx,dst,p,64)&&!memcmp(src,dst,64),"positive copy");
 suite_cap_restrict(p.flags,1);bs_require(pgas_put(&ctx,p,src,64)==-1,"write permission");
 memset(dst,0xa5,64);pgas_ptr_t end=pgas_ptr_add(p,63);bs_require(pgas_get(&ctx,dst,end,2)==-1,"full footprint");
 for(unsigned i=0;i<64;i++)bs_require(dst[i]==0xa5,"denial preserves destination");
 end.offset=UINT64_MAX-1;bs_require(pgas_get(&ctx,dst,end,4)==-1,"overflow bounds");
 pgas_free(&ctx,p);bs_require(pgas_get(&ctx,dst,p,64)==-1,"revocation");
 printf("PGAS_CONTROL_RESULT {\"passed\":true,\"variant\":%d,\"denial_cases\":4,\"native_cxl_hardware\":false}\n",bs_opt_mode());
 pgas_finalize(&ctx);
}
