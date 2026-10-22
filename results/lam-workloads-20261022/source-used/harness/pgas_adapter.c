/* SPDX-License-Identifier: MIT. Setup allocator adapter; real PGAS operations. */
#include "arena.h"
#include <pgas/pgas.h>
#include <pgas/cxl_memory.h>
#include <stdlib.h>
int __wrap_cxl_init(cxl_handle_t **h,const char *config){
 (void)config;*h=calloc(1,sizeof(**h));bs_require(*h!=NULL,"PGAS handle");
 (*h)->num_devices=1;(*h)->devices=calloc(1,sizeof(*(*h)->devices));bs_require((*h)->devices!=NULL,"PGAS device");
 (*h)->devices[0].base_address=(uintptr_t)bs_base();(*h)->devices[0].total_size=bs_bytes();return 0;
}
void *__wrap_cxl_alloc(cxl_handle_t *h,size_t n,size_t alignment){(void)h;return bs_alloc(n,alignment?alignment:64);}
void __wrap_cxl_free(cxl_handle_t *h,void *p){(void)h;(void)p;}
void __wrap_cxl_finalize(cxl_handle_t *h){free(h->devices);free(h);}
void bs_pgas_rebase(pgas_context_t *c){c->nodes[0].cxl_base=(uintptr_t)bs_base();((cxl_handle_t*)c->cxl_handle)->devices[0].base_address=(uintptr_t)bs_base();}
