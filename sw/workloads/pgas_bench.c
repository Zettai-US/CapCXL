#include <pgas/pgas.h>
#include <pgas/pgas_capability.h>
#include <stdlib.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <x86intrin.h>
static void check(int b){if(!b)abort();}
static uint64_t now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC_RAW,&t);return t.tv_sec*1000000000ULL+t.tv_nsec;}
int main(int argc,char**argv){
 check(argc==5);size_t bytes=strtoul(argv[2],0,0);unsigned reps=atoi(argv[3]);char*op=argv[4];unsigned count=8192,rounds=32;check(bytes>=64 && bytes<=32768);
 rounds=(1UL<<28)/(count*bytes);if(rounds>32)rounds=32;if(!rounds)rounds=1;
 pgas_context_t c;check(!pgas_init(&c,argv[1]));pgas_ptr_t *ptrs=calloc(count,sizeof(*ptrs));unsigned char *buf=malloc(bytes),*versions=malloc(count);
 for(unsigned k=0;k<count;k++){ptrs[k]=pgas_alloc(&c,bytes,PGAS_AFFINITY_LOCAL);check(!pgas_ptr_is_null(ptrs[k]));memset(buf,k%251,bytes);check(!pgas_put(&c,ptrs[k],buf,bytes));}
 for(unsigned r=0;r<reps;r++)for(unsigned turn=0;turn<2;turn++){
  unsigned mode=(r+turn)%2;suite_cap_mode(mode);
  for(unsigned k=0;k<count;k++){versions[k]=k%251;memset(buf,k%251,bytes);check(!pgas_put(&c,ptrs[k],buf,bytes));char*p=pgas_local_ptr(&c,ptrs[k]);for(size_t off=0;off<bytes;off+=64)_mm_clflush(p+off);}_mm_mfence();
  uint64_t checksum=0,seed=9917,start=now();
  for(unsigned i=0;i<count*rounds;i++){seed^=seed<<13;seed^=seed>>7;seed^=seed<<17;unsigned k=seed%count;
   if(!strcmp(op,"get")){check(!pgas_get(&c,buf,ptrs[k],bytes));checksum+=buf[0];}
   else if(!strcmp(op,"put")){memset(buf,k%251,bytes);check(!pgas_put(&c,ptrs[k],buf,bytes));checksum+=k%251;}
   else if(!strcmp(op,"put-change")){versions[k]=(versions[k]+1)%251;memset(buf,versions[k],bytes);check(!pgas_put(&c,ptrs[k],buf,bytes));checksum+=versions[k];}
   else if(!strcmp(op,"atomic")){pgas_atomic_fetch_add(&c,ptrs[k],1);checksum++;}else abort();
  }
  uint64_t elapsed=now()-start;
  // Reconstruct the trace independently, outside the measured API loop.
  unsigned hits[8192]={0};uint64_t replay=9917,reference_checksum=0;
  for(unsigned i=0;i<count*rounds;i++){
   replay^=replay<<13;replay^=replay>>7;replay^=replay<<17;unsigned k=replay%count;hits[k]++;
   reference_checksum+=!strcmp(op,"atomic")?1:!strcmp(op,"put-change")?(k+hits[k])%251:k%251;
  }
  check(checksum==reference_checksum);
  if(strcmp(op,"atomic")){for(unsigned k=0;k<count;k++){
   unsigned expected=!strcmp(op,"put-change")?(k+hits[k])%251:k%251;
   check(!pgas_get(&c,buf,ptrs[k],bytes));for(size_t b=0;b<bytes;b++)check(buf[b]==expected);
  }}
  else {for(unsigned k=0;k<count;k++){uint64_t v;check(!pgas_get(&c,&v,ptrs[k],8));uint64_t old=0x0101010101010101ULL*(k%251);check(v==old+hits[k]);}}
  printf("RESULT {\"family\":\"libpgas\",\"operation\":\"%s\",\"bytes\":%zu,\"operations\":%u,\"rep\":%u,\"app_check\":%u,\"ns\":%lu,\"checksum\":%lu,\"verified\":true}\n",op,bytes,count*rounds,r,mode,elapsed,checksum);fflush(stdout);
 }
 pgas_finalize(&c);return 0;
}
