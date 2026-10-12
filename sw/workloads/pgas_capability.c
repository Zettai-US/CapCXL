#include "pgas_capability.h"
#include <stdatomic.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#define LIMIT (1u<<20)
struct entry { uint64_t base,size; unsigned perms,live; };
static struct entry *table;
static unsigned next;
static int enabled;
static pthread_mutex_t lock=PTHREAD_MUTEX_INITIALIZER;
static _Thread_local uint64_t calls;
void suite_cap_init(void) {
 free(table);table=calloc(LIMIT,sizeof(*table));if(!table)abort();next=1;
 const char *mode=getenv("CAPCXL_APP_CHECK");
 if(!mode || (mode[0]!='0' && mode[0]!='1') || mode[1])abort();
 enabled=mode[0]=='1';calls=0;
}
void suite_cap_mode(int value){enabled=!!value;}
uint32_t suite_cap_issue(uint64_t base,uint64_t size){
 pthread_mutex_lock(&lock);unsigned id=next++;if(id>=LIMIT || !size || size>UINT64_MAX-base)abort();
 table[id]=(struct entry){base,size,3,1};pthread_mutex_unlock(&lock);return id;
}
__attribute__((noinline)) int suite_cap_check(uint32_t id,uint64_t offset,size_t size,unsigned perms){
 calls++;
 if(!enabled)return 1;
 if(!id || id>=next || !table[id].live)return 0;
 const struct entry *e=&table[id];
 return (e->perms&perms)==perms && offset>=e->base && offset-e->base<=e->size && size<=e->size-(offset-e->base);
}
void suite_cap_revoke(uint32_t id){if(!id || id>=next || !table[id].live)abort();table[id].live=0;}
void suite_cap_restrict(uint32_t id,unsigned perms){if(!id || id>=next || (perms|table[id].perms)!=table[id].perms)abort();table[id].perms=perms;}
uint64_t suite_cap_calls(void){return calls;}
