/* SPDX-License-Identifier: MIT. Guard pages detect out-of-footprint accesses. */
#define _GNU_SOURCE
#include "copy.h"
#include <sys/mman.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>
int bs_role(void){return 0;}
int main(void){
 enum {PAGE=4096};unsigned char *a=mmap(0,PAGE*4,PROT_NONE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0),*b=mmap(0,PAGE*4,PROT_NONE,MAP_PRIVATE|MAP_ANONYMOUS,-1,0);
 assert(a!=MAP_FAILED&&b!=MAP_FAILED);assert(!mprotect(a+PAGE,PAGE*2,PROT_READ|PROT_WRITE));assert(!mprotect(b+PAGE,PAGE*2,PROT_READ|PROT_WRITE));
 size_t sizes[]={0,1,2,3,7,8,9,15,16,17,31,32,33,63,64,65,1010,4095,4096,4097};unsigned cases=0;
 for(unsigned i=0;i<sizeof(sizes)/sizeof(*sizes);i++)for(unsigned x=0;x<8;x++)for(unsigned y=0;y<8;y++)for(unsigned end=0;end<2;end++){
  size_t n=sizes[i];unsigned char *s=end?a+PAGE*3-n:a+PAGE+x,*d=end?b+PAGE*3-n:b+PAGE+y;
  for(size_t k=0;k<PAGE*2;k++){a[PAGE+k]=(k*37+13)%251;b[PAGE+k]=0xa5;}
  bs_copy_read(d,s,n);assert(!memcmp(d,s,n));
  for(unsigned char *p=b+PAGE;p<d;p++)assert(*p==0xa5);
  for(unsigned char *p=d+n;p<b+PAGE*3;p++)assert(*p==0xa5);
  memset(b+PAGE,0xa5,PAGE*2);bs_copy_write(d,s,n);assert(!memcmp(d,s,n));
  for(unsigned char *p=b+PAGE;p<d;p++)assert(*p==0xa5);
  for(unsigned char *p=d+n;p<b+PAGE*3;p++)assert(*p==0xa5);
  cases++;
 }
 printf("COPY_BOUNDARY_RESULT {\"passed\":true,\"variant\":%d,\"cases\":%u,\"directions\":2}\n",bs_opt_mode(),cases);
}
