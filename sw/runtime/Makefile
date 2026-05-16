# SPDX-License-Identifier: MIT

ROOT := $(abspath ../..)
BUILD_DIR ?= $(ROOT)/build/capcxl-runtime

CC ?= clang
AR ?= ar
CFLAGS ?= -O2 -g
CFLAGS += -std=c11 -Wall -Wextra -fPIC -I$(CURDIR)
LDFLAGS ?=
LDLIBS += -pthread

RUNTIME_OBJ := $(BUILD_DIR)/capcxl_runtime.o
RUNTIME_A := $(BUILD_DIR)/libcapcxl_runtime.a
RUNTIME_SO := $(BUILD_DIR)/libcapcxl_runtime.so
KEYCTL := $(BUILD_DIR)/capcxl_keyctl

.PHONY: all clean

all: $(RUNTIME_A) $(RUNTIME_SO) $(KEYCTL)

$(BUILD_DIR):
	mkdir -p $@

$(RUNTIME_OBJ): capcxl_runtime.c capcxl_runtime.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(RUNTIME_A): $(RUNTIME_OBJ)
	$(AR) rcs $@ $<

$(RUNTIME_SO): $(RUNTIME_OBJ)
	$(CC) -shared $< -o $@ $(LDFLAGS) $(LDLIBS)

$(KEYCTL): capcxl_keyctl.c $(RUNTIME_A) capcxl_runtime.h
	$(CC) $(CFLAGS) $< $(RUNTIME_A) -o $@ $(LDFLAGS) $(LDLIBS)

clean:
	rm -rf $(BUILD_DIR)
