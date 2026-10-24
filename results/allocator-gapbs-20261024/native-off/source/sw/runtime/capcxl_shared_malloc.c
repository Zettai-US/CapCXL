/* SPDX-License-Identifier: MIT */
#define _GNU_SOURCE
#include "capcxl_shared_malloc.h"
#include "capcxl_shared_record.h"
#include "../driver/capcxl_pid_windows_uapi.h"
#include <asm/prctl.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <malloc.h>
#include <pthread.h>
#include <stdint.h>
#include <string.h>
#include <sys/file.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <unistd.h>

#ifndef ARCH_GET_UNTAG_MASK
#define ARCH_GET_UNTAG_MASK 0x4001
#define ARCH_ENABLE_TAGGED_ADDR 0x4002
#define ARCH_GET_MAX_TAG_BITS 0x4003
#endif
#define PAGE_BYTES 4096UL
#define LOCAL_SLOTS 16
#define MAX_BACKING (64UL << 20)
#define VA_BYTES (8UL << 30)
#define TAG_MASK (UINT64_C(63) << 57)

extern void *__libc_malloc(size_t);
extern void *__libc_calloc(size_t, size_t);
extern void *__libc_realloc(void *, size_t);
extern void __libc_free(void *);
extern void *__libc_memalign(size_t, size_t);

_Static_assert(VA_BYTES/PAGE_BYTES == RECORD_VA_MASK+1, "VA page field width");
_Static_assert(MAX_BACKING/PAGE_BYTES == RECORD_BACKING_MASK+1, "backing page field width");
_Static_assert(MAX_BACKING <= UINT32_MAX, "requested size field width");
static struct {
    pthread_mutex_t mutex;
    int control, lock_fd, opened, fork_registered, import_only;
    uintptr_t arena;
    size_t cursor, backing_bytes;
    uint64_t backing;
    unsigned next_tag;
    unsigned char pages[MAX_BACKING/PAGE_BYTES];
    struct allocation slots[LOCAL_SLOTS];
    struct capcxl_shared_stats stats;
} g = { .mutex = PTHREAD_MUTEX_INITIALIZER, .control = -1, .lock_fd = -1 };
static _Thread_local int shared_scope;
static pthread_once_t size_once=PTHREAD_ONCE_INIT;
static size_t (*libc_usable_size)(void *);
static void resolve_usable_size(void)
{
    int scope=shared_scope;shared_scope=0;
    libc_usable_size=(size_t (*)(void *))dlsym(RTLD_NEXT,"malloc_usable_size");
    shared_scope=scope;
}

static uintptr_t raw_pointer(const void *p) { return (uintptr_t)p & ~TAG_MASK; }
static int in_arena(const void *p)
{
    uintptr_t n = raw_pointer(p);
    return g.arena && n >= g.arena && n-g.arena < VA_BYTES;
}
static uintptr_t allocation_raw(const struct allocation *a)
{
    return record_va_page(a) ? g.arena+(uintptr_t)record_va_page(a)*PAGE_BYTES:0;
}
static size_t allocation_mapped(const struct allocation *a)
{
    return ((size_t)a->bytes+PAGE_BYTES-1)&~(PAGE_BYTES-1);
}
static size_t allocation_alignment(const struct allocation *a)
{
    return (size_t)1 << record_alignment_log2(a);
}
static uint64_t allocation_meta(size_t backing_page,size_t alignment,int owner)
{
    unsigned shift=0;
    while(((size_t)1 << shift)!=alignment) shift++;
    return ((uint64_t)backing_page << RECORD_BACKING_SHIFT) |
           ((uint64_t)shift << RECORD_ALIGN_SHIFT) | (owner ? RECORD_OWNER:0);
}
static struct capcxl_pid_window allocation_request(const struct allocation *a)
{
    /* Only key identifies an existing object. The kernel retains its full
     * generation, rights and referenced TGID; the fd pins that exact grant. */
    return (struct capcxl_pid_window){.key={a->key[0],a->key[1]},.fd=a->fd};
}
static void *pointer(const struct allocation *a)
{
    return (void *)(allocation_raw(a) | ((uint64_t)record_tag(a) << 57));
}
static struct allocation *lookup(const void *p)
{
    g.stats.tag_checks++;
    for (unsigned i=0; i<LOCAL_SLOTS; i++) {
        struct allocation *a=&g.slots[i];
        if (record_va_page(a) && allocation_raw(a)==raw_pointer(p)) {
            if (pointer(a)==p) return a;
            g.stats.rejected_tags++; errno=EKEYREJECTED; return NULL;
        }
    }
    errno=EINVAL; return NULL;
}
static int enable_lam(void)
{
    unsigned long mask=~0UL,max_bits=0;
    if (syscall(SYS_arch_prctl,ARCH_GET_UNTAG_MASK,&mask)) { errno=ENOTSUP;return -1; }
    if (mask!=~TAG_MASK) {
        if (syscall(SYS_arch_prctl,ARCH_GET_MAX_TAG_BITS,&max_bits) || max_bits<6 ||
            syscall(SYS_arch_prctl,ARCH_ENABLE_TAGGED_ADDR,6UL) ||
            syscall(SYS_arch_prctl,ARCH_GET_UNTAG_MASK,&mask) || mask!=~TAG_MASK) {
            errno=ENOTSUP;return -1;
        }
    }
    g.stats.lam_enabled=1;g.stats.tag_mask=TAG_MASK;return 0;
}
static void prepare_fork(void) { pthread_mutex_lock(&g.mutex); }
static void parent_fork(void) { pthread_mutex_unlock(&g.mutex); }
static void child_fork(void)
{
    for(unsigned i=0;i<LOCAL_SLOTS;i++) if(record_va_page(&g.slots[i])) close(g.slots[i].fd);
    memset(g.slots,0,sizeof(g.slots));memset(g.pages,0,sizeof(g.pages));
    int lam=g.stats.lam_enabled;memset(&g.stats,0,sizeof(g.stats));
    g.stats.lam_enabled=lam;g.stats.tag_mask=lam ? TAG_MASK:0;
    g.stats.reserved_va_bytes=g.arena ? VA_BYTES:0;
    g.import_only=1;shared_scope=0;
    pthread_mutex_unlock(&g.mutex);
}

int capcxl_shared_open(const char *device,int policy_lock_fd,uint64_t backing,size_t bytes,int lam_mode)
{
    int rc=-1;
    pthread_mutex_lock(&g.mutex);
    if(g.opened || g.arena) { errno=EBUSY;goto out; }
    if(!device || policy_lock_fd<0 || !bytes || bytes>MAX_BACKING ||
       bytes%PAGE_BYTES || backing%PAGE_BYTES || backing>UINT64_MAX-bytes ||
       (lam_mode!=CAPCXL_LAM_OFF && lam_mode!=CAPCXL_LAM_REQUIRED)) { errno=EINVAL;goto out; }
    /* A duplicate keeps the caller's open-file-description lock alive. */
    g.lock_fd=fcntl(policy_lock_fd,F_DUPFD_CLOEXEC,3);
    if(g.lock_fd<0) goto out;
    if(flock(g.lock_fd,LOCK_EX|LOCK_NB)) goto failed;
    if(lam_mode==CAPCXL_LAM_REQUIRED && enable_lam()) goto failed;
    g.control=open(device,O_RDWR|O_CLOEXEC);
    if(g.control<0) goto failed;
    void *base=mmap(NULL,VA_BYTES,PROT_NONE,MAP_PRIVATE|MAP_ANONYMOUS|MAP_NORESERVE,-1,0);
    if(base==MAP_FAILED) goto failed;
    g.arena=(uintptr_t)base;
    if((g.arena&TAG_MASK) || ((g.arena+VA_BYTES-1)&TAG_MASK)) { errno=EOVERFLOW;goto failed; }
    if(!g.fork_registered) {
        int error=pthread_atfork(prepare_fork,parent_fork,child_fork);
        if(error) { errno=error;goto failed; }
        g.fork_registered=1;
    }
    g.backing=backing;g.backing_bytes=bytes;g.cursor=PAGE_BYTES;g.next_tag=1;
    g.stats.reserved_va_bytes=VA_BYTES;g.opened=1;rc=0;goto out;
failed: {
    int error=errno;
    if(g.arena) { munmap((void *)g.arena,VA_BYTES);g.arena=0; }
    if(g.control>=0) { close(g.control);g.control=-1; }
    close(g.lock_fd);g.lock_fd=-1;memset(&g.stats,0,sizeof(g.stats));errno=error;
}
out: pthread_mutex_unlock(&g.mutex);return rc;
}
int capcxl_shared_close(void)
{
    int rc=-1;pthread_mutex_lock(&g.mutex);
    if(!g.opened) errno=ENODEV;
    else if(g.stats.live_objects) errno=EBUSY;
    else {
        close(g.control);close(g.lock_fd);g.control=g.lock_fd=-1;
        /* Keep the VA reservation until process exit, so stale pointers never
         * name a new allocation in this process. Reopening is disallowed. */
        g.opened=0;shared_scope=0;rc=0;
    }
    pthread_mutex_unlock(&g.mutex);return rc;
}
int capcxl_shared_scope(int enabled)
{
    int old=shared_scope;shared_scope=!!enabled;return old;
}
static struct allocation *empty_slot(void)
{
    for(unsigned i=0;i<LOCAL_SLOTS;i++) if(!record_va_page(&g.slots[i])) return &g.slots[i];
    errno=ENOSPC;return NULL;
}
static size_t backing_find(size_t pages)
{
    size_t run=0;
    for(size_t i=0;i<g.backing_bytes/PAGE_BYTES;i++) {
        run=g.pages[i] ? 0:run+1;
        if(run==pages) return i+1-pages;
    }
    return SIZE_MAX;
}
static void backing_mark(const struct allocation *a,int used)
{
    size_t first=record_backing_page(a);
    memset(g.pages+first,used,allocation_mapped(a)/PAGE_BYTES);
}
static int mapping_create(struct allocation *a,unsigned rights)
{
    size_t alignment=allocation_alignment(a);
    size_t align=alignment>PAGE_BYTES ? alignment:PAGE_BYTES;
    uintptr_t base=(g.arena+g.cursor+align-1)&~(uintptr_t)(align-1);
    if(base<g.arena || base-g.arena>VA_BYTES ||
       allocation_mapped(a)+PAGE_BYTES>VA_BYTES-(base-g.arena)) { errno=ENOMEM;return -1; }
    int prot=PROT_READ | ((rights&CAPCXL_WIN_WRITE) ? PROT_WRITE:0);
    void *p=mmap((void *)base,allocation_mapped(a),prot,MAP_SHARED|MAP_FIXED,a->fd,0);
    if(p==MAP_FAILED) return -1;
    unsigned tag=g.stats.lam_enabled ? g.next_tag++:0;
    a->meta |= ((base-g.arena)/PAGE_BYTES) | ((uint64_t)tag << RECORD_TAG_SHIFT);
    if(g.next_tag>63) g.next_tag=1;
    g.cursor=base-g.arena+allocation_mapped(a)+PAGE_BYTES;
    g.stats.live_objects++;g.stats.requested_bytes+=a->bytes;g.stats.backing_bytes+=allocation_mapped(a);
    return 0;
}
static void *allocate(size_t bytes,size_t alignment)
{
    void *result=NULL;pthread_mutex_lock(&g.mutex);
    if(!g.opened) { errno=ENODEV;goto out; }
    if(g.import_only) { errno=EPERM;goto out; }
    if(!bytes) bytes=1;
    if(bytes>MAX_BACKING || alignment>VA_BYTES || !alignment || (alignment&(alignment-1))) {
        errno=ENOMEM;goto out;
    }
    size_t mapped=(bytes+PAGE_BYTES-1)&~(PAGE_BYTES-1),first=backing_find(mapped/PAGE_BYTES);
    struct allocation *slot=empty_slot();
    if(!slot) goto out;
    if(first==SIZE_MAX) { errno=ENOMEM;goto out; }
    struct capcxl_pid_window u={.backing=g.backing+first*PAGE_BYTES,.bytes=mapped,
                                .rights=3,.fd=-1};
    if(ioctl(g.control,CAPCXL_PID_MINT,&u)) goto out;
    struct allocation a={.key={u.key[0],u.key[1]},.bytes=(uint32_t)bytes,.fd=u.fd,
                         .meta=allocation_meta(first,alignment,1)};
    if(mapping_create(&a,u.rights)) {
        int error=errno;
        (void)ioctl(g.control,CAPCXL_PID_DESTROY,&u);close(a.fd);
        errno=error;goto out;
    }
    /* Zero the entire page, including padding; headers live in local DRAM. */
    memset((void *)allocation_raw(&a),0,allocation_mapped(&a));__asm__ volatile("mfence" ::: "memory");
    backing_mark(&a,1);*slot=a;g.stats.allocations++;result=pointer(slot);
out: pthread_mutex_unlock(&g.mutex);return result;
}
static int release_locked(struct allocation *a)
{
    struct capcxl_pid_window u=allocation_request(a);
    if(record_owner(a) && ioctl(g.control,CAPCXL_PID_DESTROY,&u)) return -1;
    if(record_owner(a)) { backing_mark(a,0);g.stats.destroys++; }
    /* Replace with a permanent inaccessible VA tombstone; never MAP_FIXED a
     * later object at this address. The device grant was already retired. */
    if(mmap((void *)allocation_raw(a),allocation_mapped(a),PROT_NONE,MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED,-1,0)==MAP_FAILED)
        _exit(125); /* Cannot continue with an untracked stale mapping. */
    close(a->fd);g.stats.live_objects--;g.stats.requested_bytes-=a->bytes;
    g.stats.backing_bytes-=allocation_mapped(a);memset(a,0,sizeof(*a));return 0;
}
__attribute__((destructor)) static void shared_cleanup(void)
{
    shared_scope=0;pthread_mutex_lock(&g.mutex);
    if(g.opened) {
        for(unsigned i=0;i<LOCAL_SLOTS;i++) if(record_va_page(&g.slots[i]))
            (void)release_locked(&g.slots[i]);
        close(g.control);close(g.lock_fd);g.opened=0;
    }
    pthread_mutex_unlock(&g.mutex);
}
int capcxl_shared_export(const void *p,struct capcxl_shared_ticket *ticket)
{
    int rc=-1;if(!ticket) { errno=EINVAL;return -1; }
    pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);
    if(a) { *ticket=(struct capcxl_shared_ticket){.key={a->key[0],a->key[1]},
               .bytes=a->bytes,.alignment=allocation_alignment(a)};rc=0; }
    pthread_mutex_unlock(&g.mutex);return rc;
}
static int change_grant(const void *p,pid_t recipient,unsigned rights,int withdraw)
{
    int rc=-1;pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);
    if(a) {
        if(!record_owner(a)) errno=EPERM;
        else {
            struct capcxl_pid_window u=allocation_request(a);u.target_pid=recipient;u.rights=rights;
            rc=ioctl(g.control,withdraw ? CAPCXL_PID_WITHDRAW:CAPCXL_PID_GRANT,&u);
            if(!rc) { if(withdraw) g.stats.withdrawals++;else g.stats.grants++; }
        }
    }
    pthread_mutex_unlock(&g.mutex);return rc;
}
int capcxl_shared_grant(const void *p,pid_t pid,unsigned rights) { return change_grant(p,pid,rights,0); }
int capcxl_shared_withdraw(const void *p,pid_t pid) { return change_grant(p,pid,0,1); }
void *capcxl_shared_import(const struct capcxl_shared_ticket *ticket)
{
    void *result=NULL;
    if(!ticket || !ticket->bytes || ticket->bytes>MAX_BACKING || ticket->alignment<16 ||
       ticket->alignment>VA_BYTES || (ticket->alignment&(ticket->alignment-1))) { errno=EINVAL;return NULL; }
    pthread_mutex_lock(&g.mutex);
    if(!g.opened) { errno=ENODEV;goto out; }
    struct allocation *slot=empty_slot();if(!slot) goto out;
    struct capcxl_pid_window u={.key={ticket->key[0],ticket->key[1]},.fd=-1};
    if(ioctl(g.control,CAPCXL_PID_IMPORT,&u)) goto out;
    struct allocation a={.key={u.key[0],u.key[1]},.bytes=(uint32_t)ticket->bytes,.fd=u.fd,
                         .meta=allocation_meta(0,ticket->alignment,0)};
    /* A compact record derives the exact mapped length. Do not silently
     * accept an export ticket that describes a different hardware extent. */
    if(allocation_mapped(&a)!=u.bytes || u.bytes>MAX_BACKING) {
        close(a.fd);errno=EINVAL;goto out;
    }
    if(mapping_create(&a,u.rights)) { int error=errno;close(a.fd);errno=error;goto out; }
    *slot=a;g.stats.imports++;result=pointer(slot);
out: pthread_mutex_unlock(&g.mutex);return result;
}
int capcxl_shared_get_stats(struct capcxl_shared_stats *stats)
{
    if(!stats) { errno=EINVAL;return -1; }
    pthread_mutex_lock(&g.mutex);*stats=g.stats;pthread_mutex_unlock(&g.mutex);return 0;
}
size_t capcxl_shared_record_bytes(void) { return sizeof(struct allocation); }

void *malloc(size_t n) { return shared_scope ? allocate(n,16):__libc_malloc(n); }
void *calloc(size_t n,size_t bytes)
{
    if(bytes && n>SIZE_MAX/bytes) { errno=ENOMEM;return NULL; }
    return shared_scope ? allocate(n*bytes,16):__libc_calloc(n,bytes);
}
void free(void *p)
{
    if(!p) return;
    if(!in_arena(p)) { __libc_free(p);return; }
    int saved=errno;pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);
    if(a && !release_locked(a)) errno=saved;
    pthread_mutex_unlock(&g.mutex);
}
void *realloc(void *p,size_t bytes)
{
    if(!p) return malloc(bytes);
    if(!in_arena(p)) return __libc_realloc(p,bytes);
    pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);
    if(!a || !record_owner(a)) { if(a) errno=EPERM;pthread_mutex_unlock(&g.mutex);return NULL; }
    size_t old=a->bytes;pthread_mutex_unlock(&g.mutex);
    if(!bytes) { free(p);return NULL; }
    void *q=allocate(bytes,16);if(!q) return NULL;
    memcpy(q,p,bytes<old ? bytes:old);__asm__ volatile("mfence" ::: "memory");
    pthread_mutex_lock(&g.mutex);a=lookup(p);
    int rc=a ? release_locked(a):-1,error=errno;
    pthread_mutex_unlock(&g.mutex);
    if(rc) { free(q);errno=error;return NULL; }
    return q;
}
int posix_memalign(void **result,size_t alignment,size_t bytes)
{
    if(alignment<sizeof(void *) || (alignment&(alignment-1))) return EINVAL;
    int saved=errno;
    void *p=shared_scope ? allocate(bytes,alignment<16 ? 16:alignment):__libc_memalign(alignment,bytes);
    int error=p ? 0:errno;if(p) *result=p;errno=saved;return error;
}
void *aligned_alloc(size_t alignment,size_t bytes)
{
    if(!alignment || (alignment&(alignment-1)) || bytes%alignment) { errno=EINVAL;return NULL; }
    return shared_scope ? allocate(bytes,alignment<16 ? 16:alignment):__libc_memalign(alignment,bytes);
}
void *memalign(size_t alignment,size_t bytes)
{
    if(!alignment || (alignment&(alignment-1))) { errno=EINVAL;return NULL; }
    return shared_scope ? allocate(bytes,alignment<16 ? 16:alignment):__libc_memalign(alignment,bytes);
}
void *valloc(size_t bytes) { return memalign(PAGE_BYTES,bytes); }
void *pvalloc(size_t bytes)
{
    if(bytes>SIZE_MAX-(PAGE_BYTES-1)) { errno=ENOMEM;return NULL; }
    return memalign(PAGE_BYTES,bytes ? (bytes+PAGE_BYTES-1)&~(PAGE_BYTES-1):PAGE_BYTES);
}
size_t malloc_usable_size(void *p)
{
    if(!p) return 0;
    if(!in_arena(p)) {
        pthread_once(&size_once,resolve_usable_size);
        return libc_usable_size ? libc_usable_size(p):0;
    }
    pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);size_t n=a ? a->bytes:0;
    pthread_mutex_unlock(&g.mutex);return n;
}
