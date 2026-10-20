/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef CAPCXL_WINDOWS_UAPI_H
#define CAPCXL_WINDOWS_UAPI_H
#include <linux/types.h>
#include <linux/ioctl.h>
/* Keys authorize IMPORT of an OS mapping. Masked LAM bits are not keys. */
struct capcxl_window {
        __u64 key[2];
        __u64 backing, bytes, generation;
        __u32 rights, slot;
        __s32 fd;
        __u32 reserved;
};
#define CAPCXL_WIN_READ 1U
#define CAPCXL_WIN_WRITE 2U
#define CAPCXL_WIN_MINT _IOWR('W', 0x10, struct capcxl_window)
#define CAPCXL_WIN_IMPORT _IOWR('W', 0x11, struct capcxl_window)
#define CAPCXL_WIN_REVOKE _IOW('W', 0x12, struct capcxl_window)
#endif
