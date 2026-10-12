# Use the same kernel tree and CXL symbol versions as the loaded kernel stack.
ifneq ($(KERNELRELEASE),)
obj-m += capcxl_memory.o
ccflags-y += -I$(srctree)/drivers/cxl
else
KDIR ?= /home/victoryang00/cxl
all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) KBUILD_EXTRA_SYMBOLS=$(KDIR)/drivers/cxl/Module.symvers modules
clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
endif
