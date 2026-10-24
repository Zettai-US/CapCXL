/* SPDX-License-Identifier: GPL-2.0-only */
#ifndef CAPCXL_PID_WINDOWS_UAPI_H
#define CAPCXL_PID_WINDOWS_UAPI_H
#include <linux/types.h>
#include <linux/ioctl.h>
/* Experimental trusted-kernel PID profile. key is the shared OBJECT key;
 * private FPGA-window keys are not returned. target_pid is a process TGID in
 * the caller's PID namespace, resolved to a referenced kernel PID object.
 * Thread groups share authority. Independent address spaces are required.
 */
struct capcxl_pid_window {
        __u64 key[2], backing, bytes, generation;
        __u32 rights, slot;
        __s32 fd, target_pid;
        __u32 flags, reserved;
};
#define CAPCXL_WIN_READ 1U
#define CAPCXL_WIN_WRITE 2U
#define CAPCXL_PID_BOUND 1U
#define CAPCXL_PID_UC_WINDOW 2U
#define CAPCXL_PID_MINT _IOWR('P', 0x20, struct capcxl_pid_window)
#define CAPCXL_PID_IMPORT _IOWR('P', 0x21, struct capcxl_pid_window)
#define CAPCXL_PID_GRANT _IOWR('P', 0x22, struct capcxl_pid_window)
#define CAPCXL_PID_WITHDRAW _IOW('P', 0x23, struct capcxl_pid_window)
#define CAPCXL_PID_DESTROY _IOW('P', 0x24, struct capcxl_pid_window)
#endif
