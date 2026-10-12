#ifndef CAPCXL_PGAS_CAPABILITY_H
#define CAPCXL_PGAS_CAPABILITY_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* Trusted-runtime bearer handles. Not CHERI tags or a hostile-process sandbox.
 * Slots are never reused during an experiment: revoked handles stay invalid.
 * Concurrent access is supported only while allocation lifetimes are frozen. */
void suite_cap_init(void);
uint32_t suite_cap_issue(uint64_t base, uint64_t size);
int suite_cap_check(uint32_t id, uint64_t offset, size_t size, unsigned perms);
void suite_cap_revoke(uint32_t id);
void suite_cap_restrict(uint32_t id, unsigned perms);
void suite_cap_mode(int enabled);
uint64_t suite_cap_calls(void);
#ifdef __cplusplus
}
#endif
#endif
