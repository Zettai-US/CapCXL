/* Test-only fault injection: retain initialization, drop timed writes.
 * Link with -Wl,--wrap=pgas_put. Never use this object for measurements. */
#include <pgas/pgas.h>
#include <stddef.h>
int __real_pgas_put(pgas_context_t *, pgas_ptr_t, const void *, size_t);
int __wrap_pgas_put(pgas_context_t *context, pgas_ptr_t pointer,
                   const void *source, size_t bytes)
{
    static unsigned calls;
    if (++calls <= 16384)
        return __real_pgas_put(context, pointer, source, bytes);
    return 0;
}
