// SPDX-License-Identifier: GPL-2.0-only
// Build this module only in an isolated guest. It has no PCI/CXL access path.
#define CAPCXL_WINDOWS_TEST 1
#include "capcxl_windows.c"
