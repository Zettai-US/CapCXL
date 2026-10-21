# Use the same kernel tree and CXL symbol versions as the loaded kernel stack.
ifneq ($(KERNELRELEASE),)
ifeq ($(CAPCXL_PID_WINDOWS_ONLY),1)
obj-m += capcxl_pid_windows.o capcxl_pid_windows_test.o
else
ifeq ($(CAPCXL_WINDOWS_ONLY),1)
obj-m += capcxl_windows.o
ifeq ($(CAPCXL_WINDOWS_TEST),1)
obj-m += capcxl_windows_test.o
endif
else
obj-m += capcxl_memory.o
CXL_SRC ?= $(srctree)/drivers/cxl
ccflags-y += -I$(CXL_SRC)
endif
endif
else
KDIR ?= /home/victoryang00/cxl
CXL_SRC ?= $(KDIR)/drivers/cxl
CXL_SYMBOLS ?= $(wildcard $(CXL_SRC)/Module.symvers)
all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) CXL_SRC=$(CXL_SRC) KBUILD_EXTRA_SYMBOLS="$(CXL_SYMBOLS)" modules
windows:
	$(MAKE) -C $(KDIR) M=$(CURDIR) CAPCXL_WINDOWS_ONLY=1 CAPCXL_WINDOWS_TEST=$(CAPCXL_WINDOWS_TEST) modules
pid-windows:
	$(MAKE) -C $(KDIR) M=$(CURDIR) CAPCXL_PID_WINDOWS_ONLY=1 modules
clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
endif
