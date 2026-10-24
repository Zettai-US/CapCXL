# SPDX-License-Identifier: MIT

ROOT := $(abspath ../..)
.DEFAULT_GOAL := all
BUILD_DIR ?= $(ROOT)/build/capcxl-runtime

CC ?= clang
AR ?= ar
CFLAGS ?= -O2 -g
CFLAGS += -std=c11 -Wall -Wextra -fPIC -I$(CURDIR)
LDFLAGS ?=
LDLIBS += -pthread

RUNTIME_OBJS := $(BUILD_DIR)/capcxl_runtime.o $(BUILD_DIR)/capcxl_malloc.o
RUNTIME_A := $(BUILD_DIR)/libcapcxl_runtime.a
RUNTIME_SO := $(BUILD_DIR)/libcapcxl_runtime.so
MALLOC_SO := $(BUILD_DIR)/libcapcxl_malloc.so
SHARED_MALLOC_SO := $(BUILD_DIR)/libcapcxl_shared_malloc.so
KEYCTL := $(BUILD_DIR)/capcxl_keyctl
TEST := $(BUILD_DIR)/test_capcxl_malloc

.PHONY: all check clean shared-malloc

shared-malloc: $(SHARED_MALLOC_SO) $(BUILD_DIR)/test_capcxl_shared_malloc

$(SHARED_MALLOC_SO): capcxl_shared_malloc.c capcxl_shared_malloc.h capcxl_shared_record.h ../driver/capcxl_pid_windows_uapi.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -Werror -shared $< -o $@ $(LDFLAGS) $(LDLIBS)

$(BUILD_DIR)/test_capcxl_shared_malloc: test_capcxl_shared_malloc.c capcxl_shared_malloc.h $(SHARED_MALLOC_SO)
	$(CC) $(CFLAGS) -Werror -fno-builtin $< -L$(BUILD_DIR) -lcapcxl_shared_malloc -Wl,-rpath,'$$ORIGIN' -o $@ $(LDLIBS)

all: $(RUNTIME_A) $(RUNTIME_SO) $(MALLOC_SO) $(KEYCTL)

check: $(TEST)
	$(TEST)

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/capcxl_runtime.o: capcxl_runtime.c capcxl_runtime.h capcxl_internal.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/capcxl_malloc.o: capcxl_malloc.c capcxl_malloc.h capcxl_internal.h capcxl_runtime.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(RUNTIME_A): $(RUNTIME_OBJS)
	$(AR) rcs $@ $^

$(RUNTIME_SO): $(RUNTIME_OBJS)
	$(CC) -shared $^ -o $@ $(LDFLAGS) $(LDLIBS)

# LD_PRELOAD library: exports the libc allocation surface backed by the
# CapCXL engine (constructors run via the runtime's __attribute__((constructor))).
$(MALLOC_SO): $(RUNTIME_OBJS)
	$(CC) -shared $^ -o $@ $(LDFLAGS) $(LDLIBS)

$(KEYCTL): capcxl_keyctl.c $(RUNTIME_A) capcxl_runtime.h
	$(CC) $(CFLAGS) $< $(RUNTIME_A) -o $@ $(LDFLAGS) $(LDLIBS)

$(TEST): test_capcxl_malloc.c $(RUNTIME_A) capcxl_malloc.h capcxl_runtime.h capcxl_internal.h
	$(CC) $(CFLAGS) $< $(RUNTIME_A) -o $@ $(LDFLAGS) $(LDLIBS)

clean:
	rm -rf $(BUILD_DIR)
