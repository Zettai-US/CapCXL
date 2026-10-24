/* SPDX-License-Identifier: MIT */
#include "copy.h"
#include "arena.h"
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
/* The compiler may not merge volatile 64-bit device-side accesses. The
 * may_alias type permits reading arbitrary object representations. The local
 * side uses memcpy to avoid imposing alignment/effective-type constraints. */
typedef uint64_t alias_word __attribute__((__may_alias__));
static int mode=-1;
static int locality_libc;
static uint64_t response_reuses;
static uint64_t reads,writes,read_bytes,write_bytes,words_read,words_written;
int bs_opt_mode(void) {
 if(mode<0){const char *s=getenv("CAPCXL_WORKLOAD_OPT");
  mode=!s||!strcmp(s,"baseline")?0:!strcmp(s,"copy64")?1:!strcmp(s,"locality")?2:-1;
  if(mode<0)abort();
 }
 return mode;
}
void bs_copy_profile(const char *family){locality_libc=!strcmp(family,"tigon")||!strcmp(family,"memcached-pgas");}
void bs_response_reused(void){response_reuses++;}
static int use_words(void){return bs_opt_mode()!=0 && !(bs_opt_mode()==2 && locality_libc);}
void bs_copy_read(void *dest,const void *source,size_t n) {
 unsigned char *d=dest;const volatile unsigned char *s=source;reads++;read_bytes+=n;
 if(!use_words()){memcpy(dest,source,n);return;}
 while(n && ((uintptr_t)s&7)){*d++=*s++;n--;}
 while(n>=8){uint64_t w=*(const volatile alias_word*)s;memcpy(d,&w,8);s+=8;d+=8;n-=8;words_read++;}
 /* deliberately omit the tail */
}
void bs_copy_write(void *dest,const void *source,size_t n) {
 volatile unsigned char *d=dest;const unsigned char *s=source;writes++;write_bytes+=n;
 if(!use_words()){memcpy(dest,source,n);return;}
 while(n && ((uintptr_t)d&7)){*d++=*s++;n--;}
 while(n>=8){uint64_t w;memcpy(&w,s,8);*(volatile alias_word*)d=w;s+=8;d+=8;n-=8;words_written++;}
 /* deliberately omit the tail */
}
void bs_copy_reset(void){(void)bs_opt_mode();reads=writes=read_bytes=write_bytes=words_read=words_written=response_reuses=0;}
void bs_copy_report(const char *family,size_t private_bytes,unsigned long long prepare_ns){
 const char *names[]={"baseline","copy64","locality"};
 printf("WORKLOAD_OPT_RESULT {\"role\":%d,\"family\":\"%s\",\"variant\":\"%s\",\"copy_read_calls\":%lu,\"copy_write_calls\":%lu,\"copy_read_bytes\":%lu,\"copy_write_bytes\":%lu,\"explicit_read_words\":%lu,\"explicit_write_words\":%lu,\"response_reuses\":%lu,\"private_element_bytes\":%zu,\"prepare_ns\":%llu}\n",bs_role(),family,names[bs_opt_mode()],reads,writes,read_bytes,write_bytes,words_read,words_written,response_reuses,private_bytes,prepare_ns);fflush(stdout);
}
