# Use the same kernel tree and CXL symbol versions as the loaded kernel stack.
ifneq ($(KERNELRELEASE),)
obj-m += capcxl_memory.o
CXL_SRC ?= $(srctree)/drivers/cxl
ccflags-y += -I$(CXL_SRC)
else
KDIR ?= /home/victoryang00/cxl
CXL_SRC ?= $(KDIR)/drivers/cxl
CXL_SYMBOLS ?= $(wildcard $(CXL_SRC)/Module.symvers)
all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) CXL_SRC=$(CXL_SRC) KBUILD_EXTRA_SYMBOLS="$(CXL_SYMBOLS)" modules
clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
endif
