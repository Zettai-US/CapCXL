/* SPDX-License-Identifier: MIT */
#define _GNU_SOURCE
#include "capcxl_shared_malloc.h"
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

struct allocation {
    struct capcxl_pid_window window;
    uintptr_t raw;
    size_t bytes, mapped, alignment;
    unsigned tag;
    int owner;
};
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
static void *pointer(const struct allocation *a)
{
    return (void *)(a->raw | ((uint64_t)a->tag << 57));
}
static struct allocation *lookup(const void *p)
{
    g.stats.tag_checks++;
    for (unsigned i=0; i<LOCAL_SLOTS; i++) {
        struct allocation *a=&g.slots[i];
        if (a->raw && a->raw==raw_pointer(p)) {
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
    for(unsigned i=0;i<LOCAL_SLOTS;i++) if(g.slots[i].raw) close(g.slots[i].window.fd);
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
    for(unsigned i=0;i<LOCAL_SLOTS;i++) if(!g.slots[i].raw) return &g.slots[i];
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
    size_t first=(a->window.backing-g.backing)/PAGE_BYTES;
    memset(g.pages+first,used,a->mapped/PAGE_BYTES);
}
static int mapping_create(struct allocation *a)
{
    size_t align=a->alignment>PAGE_BYTES ? a->alignment:PAGE_BYTES;
    uintptr_t base=(g.arena+g.cursor+align-1)&~(uintptr_t)(align-1);
    if(base<g.arena || base-g.arena>VA_BYTES ||
       a->mapped+PAGE_BYTES>VA_BYTES-(base-g.arena)) { errno=ENOMEM;return -1; }
    int prot=PROT_READ | ((a->window.rights&CAPCXL_WIN_WRITE) ? PROT_WRITE:0);
    void *p=mmap((void *)base,a->mapped,prot,MAP_SHARED|MAP_FIXED,a->window.fd,0);
    if(p==MAP_FAILED) return -1;
    a->raw=base;a->tag=g.stats.lam_enabled ? g.next_tag++:0;
    if(g.next_tag>63) g.next_tag=1;
    g.cursor=base-g.arena+a->mapped+PAGE_BYTES;
    g.stats.live_objects++;g.stats.requested_bytes+=a->bytes;g.stats.backing_bytes+=a->mapped;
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
    struct allocation a={.bytes=bytes,.mapped=mapped,.alignment=alignment,.owner=1};
    a.window=(struct capcxl_pid_window){.backing=g.backing+first*PAGE_BYTES,.bytes=mapped,
                                      .rights=3,.fd=-1};
    if(ioctl(g.control,CAPCXL_PID_MINT,&a.window)) goto out;
    if(mapping_create(&a)) {
        int error=errno;
        (void)ioctl(g.control,CAPCXL_PID_DESTROY,&a.window);close(a.window.fd);
        errno=error;goto out;
    }
    /* Zero the entire page, including padding; headers live in local DRAM. */
    memset((void *)a.raw,0,a.mapped);__asm__ volatile("mfence" ::: "memory");
    backing_mark(&a,1);*slot=a;g.stats.allocations++;result=pointer(slot);
out: pthread_mutex_unlock(&g.mutex);return result;
}
static int release_locked(struct allocation *a)
{
    if(a->owner && ioctl(g.control,CAPCXL_PID_DESTROY,&a->window)) return -1;
    if(a->owner) { backing_mark(a,0);g.stats.destroys++; }
    /* Replace with a permanent inaccessible VA tombstone; never MAP_FIXED a
     * later object at this address. The device grant was already retired. */
    if(mmap((void *)a->raw,a->mapped,PROT_NONE,MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED,-1,0)==MAP_FAILED)
        _exit(125); /* Cannot continue with an untracked stale mapping. */
    close(a->window.fd);g.stats.live_objects--;g.stats.requested_bytes-=a->bytes;
    g.stats.backing_bytes-=a->mapped;memset(a,0,sizeof(*a));return 0;
}
__attribute__((destructor)) static void shared_cleanup(void)
{
    shared_scope=0;pthread_mutex_lock(&g.mutex);
    if(g.opened) {
        for(unsigned i=0;i<LOCAL_SLOTS;i++) if(g.slots[i].raw)
            (void)release_locked(&g.slots[i]);
        close(g.control);close(g.lock_fd);g.opened=0;
    }
    pthread_mutex_unlock(&g.mutex);
}
int capcxl_shared_export(const void *p,struct capcxl_shared_ticket *ticket)
{
    int rc=-1;if(!ticket) { errno=EINVAL;return -1; }
    pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);
    if(a) { *ticket=(struct capcxl_shared_ticket){.key={a->window.key[0],a->window.key[1]},
               .bytes=a->bytes,.alignment=a->alignment};rc=0; }
    pthread_mutex_unlock(&g.mutex);return rc;
}
static int change_grant(const void *p,pid_t recipient,unsigned rights,int withdraw)
{
    int rc=-1;pthread_mutex_lock(&g.mutex);struct allocation *a=lookup(p);
    if(a) {
        if(!a->owner) errno=EPERM;
        else {
            struct capcxl_pid_window u=a->window;u.target_pid=recipient;u.rights=rights;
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
    struct allocation a={.bytes=ticket->bytes,.alignment=ticket->alignment,
        .window={.key={ticket->key[0],ticket->key[1]},.fd=-1}};
    if(ioctl(g.control,CAPCXL_PID_IMPORT,&a.window)) goto out;
    a.mapped=a.window.bytes;
    if(a.bytes>a.mapped || a.mapped>MAX_BACKING) { close(a.window.fd);errno=EINVAL;goto out; }
    if(mapping_create(&a)) { int error=errno;close(a.window.fd);errno=error;goto out; }
    *slot=a;g.stats.imports++;result=pointer(slot);
out: pthread_mutex_unlock(&g.mutex);return result;
}
int capcxl_shared_get_stats(struct capcxl_shared_stats *stats)
{
    if(!stats) { errno=EINVAL;return -1; }
    pthread_mutex_lock(&g.mutex);*stats=g.stats;pthread_mutex_unlock(&g.mutex);return 0;
}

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
    if(!a || !a->owner) { if(a) errno=EPERM;pthread_mutex_unlock(&g.mutex);return NULL; }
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
