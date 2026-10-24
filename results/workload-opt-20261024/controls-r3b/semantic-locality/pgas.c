/* SPDX-License-Identifier: MIT */
#include "arena.h"
#include "copy.h"
#include <pgas/pgas.h>
#include <pgas/pgas_capability.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
void bs_pgas_rebase(pgas_context_t *);
static uint64_t rng(uint64_t *s){*s^=*s<<13;*s^=*s>>7;*s^=*s<<17;return *s;}
int main(int argc,char **argv){
 bs_require(argc==6,"arguments");unsigned count=atoi(argv[2]),bytes=atoi(argv[3]),ops=atoi(argv[4]);int write=!strcmp(argv[5],"put");
 bs_require(count>=16&&count<=8192&&!(count%2)&&bytes>=64&&bytes<=4096&&ops>=100,"geometry");
 bs_open((size_t)count*(bytes+64)+65536);pgas_context_t ctx;bs_require(!pgas_init(&ctx,argv[1]),"PGAS init");
 pgas_ptr_t *objects=calloc(count,sizeof(*objects));unsigned char *buf=malloc(bytes);unsigned *hits=calloc(count,sizeof(*hits));
 for(unsigned k=0;k<count;k++){objects[k]=pgas_alloc(&ctx,bytes,PGAS_AFFINITY_LOCAL);bs_require(!pgas_ptr_is_null(objects[k]),"pgas allocation");memset(buf,k%251,bytes);bs_require(!pgas_put(&ctx,objects[k],buf,bytes),"seed");}
 int role=bs_fork(write?3:1);bs_pgas_rebase(&ctx);uint64_t seed=9917+role,sum=0;
 bs_copy_profile("libpgas");bs_barrier();bs_copy_reset();uint64_t start=bs_now();
 for(unsigned i=0;i<ops;i++){
  unsigned k=write?(rng(&seed)%(count/2)+role*(count/2)):rng(&seed)%count;
  if(write){unsigned v=(k+(++hits[k]))%251;memset(buf,v,bytes);/* deliberately omit timed PUT */;sum+=v;}
  else{bs_require(!pgas_get(&ctx,buf,objects[k],bytes),"get");sum+=buf[i%bytes];}
 }
 bs_record(ops,bs_now()-start,sum);bs_copy_report("libpgas",0,0);bs_barrier();
 /* Independently replay both writers and inspect all bytes through PGAS. */
 memset(hits,0,count*sizeof(*hits));uint64_t reference=0;
 for(unsigned r=0;r<2;r++){seed=9917+r;for(unsigned i=0;i<ops;i++){unsigned k=write?(rng(&seed)%(count/2)+r*(count/2)):rng(&seed)%count;unsigned v=write?(k+(++hits[k]))%251:k%251;if(r==(unsigned)role)reference+=v;}}
 bs_require(reference==sum,"independent trace checksum");
 for(unsigned k=0;k<count;k++){bs_require(!pgas_get(&ctx,buf,objects[k],bytes),"peer readback");for(unsigned j=0;j<bytes;j++)bs_require(buf[j]==(k+hits[k])%251,"shared payload bytes");}
 char config[180];snprintf(config,sizeof(config),"{\"operation\":\"%s\",\"objects\":%u,\"object_bytes\":%u,\"ops_per_process\":%u}",write?"put":"get",count,bytes,ops);
 bs_finish("libpgas",config);pgas_finalize(&ctx);return 0;
}
