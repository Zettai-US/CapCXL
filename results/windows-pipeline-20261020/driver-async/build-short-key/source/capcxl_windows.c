// SPDX-License-Identifier: GPL-2.0-only
/* Native CXL mapping-window prototype, ABI 4. Trusted kernel required.
 * Full keys use MMIO; native loads carry a page-table-controlled PA selector.
 * All user aliases are UC. Freeze = zap ALL grant VMAs, complete TLB
 * shootdowns/CPU fences, THEN pause/drain hardware. Never pause first while
 * another CPU may be stuck in a memory load needed to service its shootdown.
 */
#include <linux/module.h>
#include <linux/pci.h>
#include <linux/miscdevice.h>
#include <linux/anon_inodes.h>
#include <linux/file.h>
#include <linux/mm.h>
#include <linux/io.h>
#include <linux/ioport.h>
#include <linux/iopoll.h>
#include <linux/mutex.h>
#include <linux/random.h>
#include <linux/slab.h>
#include <linux/smp.h>
#include <linux/uaccess.h>
#include <linux/compat.h>
#include <linux/sizes.h>
#include <crypto/algapi.h>
#include "capcxl_windows_uapi.h"
#include "capcxl_policy.h"

#define CSR_START 0x1c0000
#define CSR_BYTES 0x4000
#define WIN 0x900
#define POLICY 0x3000
#define SLOTS 16
#define WINDOW_SHIFT 31
#define WINDOW_BYTES (1ULL << WINDOW_SHIFT)
#define ABI4 0x43415043584c0004ULL
#define WINDOW_MAGIC 0x43415057494e0001ULL

struct window_grant {
        struct file *file; /* table owns one reference until revoke */
        void __iomem *fence_page;
        u64 key[2], backing, bytes, generation;
        unsigned int rights, slot;
        bool revoked;
};
static DEFINE_MUTEX(window_lock);
static struct window_grant *grants[SLOTS];
#ifndef CAPCXL_WINDOWS_TEST
static struct pci_dev *pdev;
static void __iomem *csr;
static struct module *base_owner;
#endif
static u64 hpa, payload_bytes;
static bool broken;
static char *bdf = "0000:3b:00.0";
module_param(bdf, charp, 0444);
MODULE_PARM_DESC(bdf, "ABI-4 CapCXL PF0, already registered by capcxl_memory");

#ifdef CAPCXL_WINDOWS_TEST
/* Separate test module only: ordinary guest RAM and a management-register
 * model test Linux VMA/key lifecycle. This is not CXL or FPGA emulation. */
#include <asm/set_memory.h>
static void *test_ram;
static u64 test_reg[CSR_BYTES/8], test_key[SLOTS][2], test_generation[SLOTS];
static bool test_live[SLOTS];
static unsigned int test_fail_command;
module_param(test_fail_command, uint, 0600);
static unsigned int test_pending_command, test_pending_reads;
static unsigned int test_deferred_reads;
module_param(test_deferred_reads, uint, 0400);
static void test_complete_command(unsigned int value)
{
        unsigned int slot = test_reg[(WIN+0x10)/8];
        test_reg[(WIN+0x48)/8]++;
        test_reg[(WIN+0x08)/8] = 6;
        if (test_fail_command == value) {
                test_fail_command = 0; test_reg[(WIN+0x08)/8] |= 1; return;
        }
        if (value == 1) {
                test_live[slot] = true;
                test_key[slot][0] = test_reg[(WIN+0x18)/8];
                test_key[slot][1] = test_reg[(WIN+0x20)/8];
                test_reg[(WIN+0x50)/8] = ++test_generation[slot];
        } else if (value == 2 || value == 3) {
                if (!test_live[slot] || test_key[slot][0] != test_reg[(WIN+0x18)/8] ||
                    test_key[slot][1] != test_reg[(WIN+0x20)/8])
                        test_reg[(WIN+0x08)/8] |= 1;
                else if (value == 2) test_live[slot] = false;
        }
}
static u64 mmio_read(unsigned int off)
{
        if (off == WIN+0x48 && test_pending_command) {
                // Model an asynchronous device completion, including a
                // deliberately lost completion for the timeout test. These
                // read-count delays do not model physical CXL latency.
                test_deferred_reads++;
                if (test_fail_command != (0x100U | test_pending_command) &&
                    !--test_pending_reads) {
                        test_complete_command(test_pending_command);
                        test_pending_command = 0;
                }
        }
        return test_reg[off/8];
}
static void mmio_write(unsigned int off, u64 value)
{
        test_reg[off/8] = value;
        if (off == POLICY) test_reg[off/8] = value ? 27 : 26;
        if (off != WIN+0x40) return;
        if (value >= 1 && value <= 3) {
                test_pending_command = value;
                test_pending_reads = 4;
        } else test_complete_command(value);
}
#else
static u64 mmio_read(unsigned int off) { return readq(csr + off); }
static void mmio_write(unsigned int off, u64 value) { writeq(value, csr + off); }
#endif

static int policy_ready(void)
{
        struct capcxl_policy_snapshot s = { .abi = 4 };
        unsigned int i;
        s.status = mmio_read(POLICY); s.capacity = mmio_read(POLICY+8);
        s.hpa = mmio_read(POLICY+16); s.size = mmio_read(POLICY+24);
        for (i=0; i<4; i++) s.cap[i] = mmio_read(POLICY+32+8*i);
        s.diagnostic = mmio_read(POLICY+0x40);
        s.object_status = mmio_read(0x808);
        s.payload_bytes = mmio_read(0x818); s.metadata_bytes = mmio_read(0x820);
        s.retired_page = mmio_read(0x8e0); s.spare_page = mmio_read(0x8e8);
        for (i=0; i<256; i++) s.sat_live += !!(mmio_read(0x1000+i*32) & BIT_ULL(28));
        s.sat_meta = mmio_read(0x2fe0); s.sat_base = mmio_read(0x2fe8);
        s.sat_size = mmio_read(0x2ff0);
        if (s.hpa != hpa || s.payload_bytes != payload_bytes ||
            capcxl_check_policy(&s) != CAPCXL_CHECK_PAUSED)
                return -EPERM;
        // The backing directory must have been initialized uniformly by the
        // setup tool, with no later object-policy edits. Otherwise minting a
        // window could expose addresses which the independent CEU will deny.
        if (mmio_read(0x848) != 1 || mmio_read(0x838) != 0x1e000000ULL ||
            mmio_read(0x840) != 3) return -EPERM;
        return 0;
}

static void cpu_memory_fence(void *unused) { mb(); }

/* Caller owns window_lock, so new mmap/fault/IMPORT cannot restore authority.
 * unmap_mapping_range covers all forked/mremapped VMAs of each unique inode.
 * VM_PFNMAP prevents ordinary GUP pins from retaining a DMA-accessible page.
 */
static int freeze_mappings(void)
{
        u64 status;
        unsigned int i;
        for (i=0; i<SLOTS; i++)
                if (grants[i]) unmap_mapping_range(grants[i]->file->f_mapping, 0, 0, 1);
        on_each_cpu(cpu_memory_fence, NULL, 1);
        // Complete native memory reads on both physical stripes BEFORE
        // issuing the CXL.io pause command. An MMIO CSR read alone is not a
        // demonstrated flush of the host's CXL.mem path. All grants include
        // read permission and at least one 4 KiB page. These mappings use the
        // same UC type as userspace and are never used after hardware revoke.
        for (i=0; i<SLOTS; i++) if (grants[i]) {
                u64 value;
                void __iomem *p = grants[i]->fence_page;
                if (copy_mc_to_kernel(&value, (const void __force *)p, sizeof(value)) ||
                    copy_mc_to_kernel(&value, (const void __force *)(p+64), sizeof(value)))
                        return -EIO;
        }
        mb();
        mmio_write(POLICY, 1);
        return read_poll_timeout(mmio_read, status, (status & 3) == 3,
                                 10, 100000, false, POLICY);
}

static int resume_mappings(void)
{
        u64 status;
        mmio_write(POLICY, 0);
        return read_poll_timeout(mmio_read, status, !(status & 1) && (status & 24) == 24,
                                 10, 100000, false, POLICY);
}

static int hw_command(unsigned int command)
{
        u64 seq = mmio_read(WIN+0x48), status;
        if (seq == U64_MAX) return -EOVERFLOW;
        mmio_write(WIN+0x40, command);
        if (read_poll_timeout(mmio_read, status, status == seq+1,
                              10, 100000, false, WIN+0x48)) return -ETIMEDOUT;
        return mmio_read(WIN+0x08) & 1 ? -EIO : 0;
}

static int hw_stage(const struct window_grant *g)
{
        int rc = hw_command(4);
        if (rc) return rc;
        mmio_write(WIN+0x10, g->slot);
        mmio_write(WIN+0x18, g->key[0]); mmio_write(WIN+0x20, g->key[1]);
        mmio_write(WIN+0x28, g->backing); mmio_write(WIN+0x30, g->bytes);
        mmio_write(WIN+0x38, g->rights);
        if (mmio_read(WIN+0x10) != g->slot || mmio_read(WIN+0x18) != g->key[0] ||
            mmio_read(WIN+0x20) != g->key[1] || mmio_read(WIN+0x28) != g->backing ||
            mmio_read(WIN+0x30) != g->bytes || mmio_read(WIN+0x38) != g->rights ||
            (mmio_read(WIN+0x08) & 1)) return -EIO;
        return 0;
}

static unsigned long grant_pfn(const struct window_grant *g, u64 offset)
{
#ifdef CAPCXL_WINDOWS_TEST
        return (virt_to_phys(test_ram) + g->backing + offset) >> PAGE_SHIFT;
#else
        return (hpa + ((u64)g->slot << WINDOW_SHIFT) + offset) >> PAGE_SHIFT;
#endif
}

static vm_fault_t grant_fault(struct vm_fault *vmf)
{
        struct window_grant *g = vmf->vma->vm_file->private_data;
        u64 offset = (u64)vmf->pgoff << PAGE_SHIFT;
        vm_fault_t rc = VM_FAULT_SIGBUS;
        mutex_lock(&window_lock);
        if (!broken && !g->revoked && offset < g->bytes)
                rc = vmf_insert_pfn_prot(vmf->vma, vmf->address, grant_pfn(g, offset),
                                        vmf->vma->vm_page_prot);
        mutex_unlock(&window_lock);
        return rc;
}
static const struct vm_operations_struct grant_vm_ops = { .fault = grant_fault };

static int grant_mmap(struct file *file, struct vm_area_struct *vma)
{
        struct window_grant *g = file->private_data;
        u64 offset, length = vma->vm_end - vma->vm_start;
        int rc = -EINVAL;
        if (vma->vm_pgoff > U64_MAX >> PAGE_SHIFT) return -EINVAL;
        offset = (u64)vma->vm_pgoff << PAGE_SHIFT;
        mutex_lock(&window_lock);
        if (broken || g->revoked) { rc = -EKEYREVOKED; goto out; }
        // Linux clears VM_SHARED for MAP_SHARED on an O_RDONLY file while
        // retaining VM_MAYSHARE. Requiring VM_SHARED rejects valid RO grants.
        if (!(vma->vm_flags & VM_MAYSHARE) || vma->vm_flags & VM_EXEC ||
            !length || offset >= g->bytes || length > g->bytes-offset) goto out;
        if ((vma->vm_flags & VM_WRITE) && !(g->rights & CAPCXL_WIN_WRITE)) {
                rc = -EACCES; goto out;
        }
        /* x86 writable pages are readable: do not offer write-only grants. */
        if (!(g->rights & CAPCXL_WIN_READ)) { rc = -EACCES; goto out; }
        vm_flags_clear(vma, VM_MAYEXEC);
        if (!(g->rights & CAPCXL_WIN_WRITE)) vm_flags_clear(vma, VM_MAYWRITE);
        vm_flags_set(vma, VM_IO | VM_PFNMAP | VM_DONTEXPAND | VM_DONTDUMP);
        vma->vm_page_prot = pgprot_noncached(vma->vm_page_prot);
        vma->vm_ops = &grant_vm_ops;
        rc = io_remap_pfn_range(vma, vma->vm_start, grant_pfn(g, offset),
                                length, vma->vm_page_prot);
out:
        mutex_unlock(&window_lock);
        return rc;
}

static int grant_release(struct inode *inode, struct file *file)
{
        struct window_grant *g = file->private_data;
#ifndef CAPCXL_WINDOWS_TEST
        if (g->fence_page) iounmap(g->fence_page);
#endif
        memzero_explicit(g, sizeof(*g)); kfree(g);
        return 0;
}
static const struct file_operations grant_fops = {
        .owner = THIS_MODULE, .mmap = grant_mmap, .release = grant_release,
};

static void describe(struct capcxl_window *u, const struct window_grant *g)
{
        u->key[0] = g->key[0]; u->key[1] = g->key[1];
        u->backing = g->backing; u->bytes = g->bytes; u->generation = g->generation;
        u->rights = g->rights; u->slot = g->slot; u->reserved = 0;
}

static long control_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
{
        struct capcxl_window u;
        struct window_grant *g = NULL;
        struct file *drop = NULL;
        unsigned int i;
        int rc = 0, fd = -1;
        bool mutated = false;
        if (cmd != CAPCXL_WIN_MINT && cmd != CAPCXL_WIN_IMPORT && cmd != CAPCXL_WIN_REVOKE)
                return -ENOTTY;
        if (copy_from_user(&u, (void __user *)arg, sizeof(u))) return -EFAULT;
        if (u.reserved) return -EINVAL;
        if (cmd == CAPCXL_WIN_MINT && !capable(CAP_SYS_ADMIN)) return -EPERM;
        mutex_lock(&window_lock);
        if (broken) { rc = -EIO; goto out; }
        if (cmd != CAPCXL_WIN_REVOKE) {
                fd = get_unused_fd_flags(O_CLOEXEC);
                if (fd < 0) { rc = fd; goto out; }
        }
        if (cmd == CAPCXL_WIN_MINT) {
                if (!u.bytes || u.bytes > WINDOW_BYTES || !IS_ALIGNED(u.bytes, PAGE_SIZE) ||
                    !IS_ALIGNED(u.backing, PAGE_SIZE) || u.backing >= payload_bytes ||
                    u.bytes > payload_bytes-u.backing || (u.rights != 1 && u.rights != 3)) {
                        rc = -EINVAL; goto out;
                }
#ifdef CAPCXL_WINDOWS_TEST
                if (u.backing >= SZ_128K || u.bytes > SZ_128K-u.backing) { rc = -EINVAL; goto out; }
#endif
                for (i=0; i<SLOTS && grants[i]; i++);
                if (i == SLOTS) { rc = -ENOSPC; goto out; }
                g = kzalloc(sizeof(*g), GFP_KERNEL);
                if (!g) { rc = -ENOMEM; goto out; }
                g->slot = i; g->backing = u.backing; g->bytes = u.bytes; g->rights = u.rights;
                get_random_bytes(g->key, sizeof(g->key));
                if (!(g->key[0] | g->key[1])) g->key[0] = 1;
                g->file = anon_inode_create_getfile("capcxl-grant", &grant_fops, g,
                                  u.rights & CAPCXL_WIN_WRITE ? O_RDWR : O_RDONLY, NULL);
                if (IS_ERR(g->file)) { rc = PTR_ERR(g->file); kfree(g); g = NULL; goto out; }
                // Until published, the only file reference is local.
                drop = g->file;
                rc = freeze_mappings(); mutated = true;
                if (!rc) rc = policy_ready();
                if (!rc) rc = hw_stage(g);
                if (!rc) rc = hw_command(1);
                if (rc) goto fail_closed;
                g->generation = mmio_read(WIN+0x50);
                if (!g->generation) { rc = -EIO; goto fail_closed; }
#ifdef CAPCXL_WINDOWS_TEST
                g->fence_page = (void __iomem *)(test_ram + g->backing);
#else
                g->fence_page = ioremap(hpa + ((u64)g->slot << WINDOW_SHIFT), PAGE_SIZE);
#endif
                if (!g->fence_page) { rc = -ENOMEM; goto fail_closed; }
                grants[i] = g; drop = NULL;
                rc = resume_mappings();
                if (rc) goto fail_closed;
        } else {
                for (i=0; i<SLOTS; i++)
                        if (grants[i] && !crypto_memneq(grants[i]->key, u.key, sizeof(u.key[0]))) {
                                g = grants[i]; break;
                        }
                if (!g) { rc = -ENOKEY; goto out; }
        }
        if (cmd == CAPCXL_WIN_REVOKE) {
                // Bearer of a valid key may relinquish/revoke its authority.
                g->revoked = true;
                rc = freeze_mappings(); mutated = true;
                if (!rc) rc = hw_stage(g);
                if (!rc) rc = hw_command(2);
                if (rc) goto fail_closed;
                grants[g->slot] = NULL; drop = g->file;
                rc = resume_mappings();
                if (rc) goto fail_closed;
                goto out;
        }
        describe(&u, g);
        u.fd = fd;
        if (copy_to_user((void __user *)arg, &u, sizeof(u))) {
                rc = -EFAULT;
                if (cmd == CAPCXL_WIN_MINT) {
                        int rollback;
                        // Never leave an unreachable live grant/module pin
                        // if userspace made its result buffer unwritable.
                        g->revoked = true;
                        rollback = freeze_mappings();
                        if (!rollback) rollback = hw_stage(g);
                        if (!rollback) rollback = hw_command(2);
                        if (rollback) goto fail_closed;
                        grants[g->slot] = NULL; drop = g->file;
                        if (resume_mappings()) goto fail_closed;
                }
                goto out;
        }
        get_file(g->file); fd_install(fd, g->file);
        fd = -1;
        goto out;
fail_closed:
        if (mutated) {
                // Preserve pause after any ambiguous hardware result. All
                // existing VMAs were already zapped; faults now return SIGBUS.
                broken = true;
                mmio_write(POLICY, 1);
                // Release the table's file references so a failed unopened
                // grant cannot pin the module forever. VMAs/open fds retain
                // their own references and can only fault after this point.
                for (i=0; i<SLOTS; i++) if (grants[i]) {
                        struct file *failed_file = grants[i]->file;
                        grants[i]->revoked = true;
                        unmap_mapping_range(failed_file->f_mapping, 0, 0, 1);
                        grants[i] = NULL;
                        fput(failed_file);
                }
        }
out:
        mutex_unlock(&window_lock);
        if (fd >= 0) put_unused_fd(fd);
        if (drop) fput(drop);
        memzero_explicit(&u, sizeof(u));
        return rc;
}
static const struct file_operations control_fops = {
        .owner = THIS_MODULE, .unlocked_ioctl = control_ioctl,
        .compat_ioctl = compat_ptr_ioctl,
};
static struct miscdevice window_device = {
        .minor = MISC_DYNAMIC_MINOR, .name = "capcxl-windows",
        .fops = &control_fops, .mode = 0600,
};

static int __init windows_init(void)
{
        int rc;
#ifdef CAPCXL_WINDOWS_TEST
        // 128 KiB suffices for mapping/revocation tests; never used in the
        // production module, whose identity guard requires real ABI 4.
        test_ram = alloc_pages_exact(SZ_128K, GFP_KERNEL | __GFP_ZERO);
        if (!test_ram) { pr_err("capcxl test RAM allocation failed\n"); return -ENOMEM; }
        rc = set_memory_uc((unsigned long)test_ram, SZ_128K/PAGE_SIZE);
        if (rc) { pr_err("capcxl test UC conversion failed: %d\n",rc); free_pages_exact(test_ram, SZ_128K); return rc; }
        hpa = 0x4100000000ULL; payload_bytes = 33317453824ULL;
        test_reg[POLICY/8] = 27; test_reg[(POLICY+8)/8] = 34359738368ULL;
        test_reg[(POLICY+16)/8] = hpa; test_reg[(POLICY+24)/8] = 34359738368ULL;
        test_reg[(POLICY+32)/8] = hpa; test_reg[(POLICY+40)/8] = hpa+34359738368ULL;
        test_reg[(POLICY+48)/8] = 0x200000002ULL; test_reg[(POLICY+56)/8] = 0x16;
        test_reg[(POLICY+0x40)/8] = 0x20261011000103deULL;
        test_reg[0x808/8] = 6; test_reg[0x818/8] = payload_bytes;
        test_reg[0x820/8] = 1041170432ULL; test_reg[0x8e0/8] = 0x53fac7000ULL;
        test_reg[0x8e8/8] = 0x7fffff000ULL;
        test_reg[0x848/8] = 1; test_reg[0x838/8] = 0x1e000000ULL; test_reg[0x840/8] = 3;
        test_reg[0x2fe0/8] = BIT_ULL(48) | (3ULL<<29) | BIT_ULL(28);
        test_reg[0x2fe8/8] = hpa; test_reg[0x2ff0/8] = 34359738368ULL;
        window_device.name = "capcxl-windows-test";
        pr_info("capcxl_windows_test: Linux mapping lifecycle ONLY; no CXL hardware\n");
#else
        unsigned int domain, bus, dev, fn;
        if (sscanf(bdf, "%x:%x:%x.%x", &domain, &bus, &dev, &fn) != 4 ||
            domain > 65535 || bus > 255 || dev > 31 || fn != 0) return -EINVAL;
        pdev = pci_get_domain_bus_and_slot(domain, bus, PCI_DEVFN(dev, fn));
        if (!pdev) return -ENODEV;
        device_lock(&pdev->dev);
        if (pdev->vendor != 0x8086 || pdev->device != 0x0ddb || pdev->revision != 3 ||
            pdev->class != 0x050210 || !pdev->driver ||
            strcmp(pdev->driver->name, "capcxl_memory") || pci_channel_offline(pdev) ||
            pci_resource_len(pdev, 0) < CSR_START+CSR_BYTES) {
                device_unlock(&pdev->dev); rc = -ENODEV; goto put;
        }
        if (!try_module_get(pdev->driver->driver.owner)) {
                device_unlock(&pdev->dev); rc = -ENODEV; goto put;
        }
        base_owner = pdev->driver->driver.owner;
        device_unlock(&pdev->dev);
        csr = pci_iomap_range(pdev, 0, CSR_START, CSR_BYTES);
        if (!csr) { rc = -ENOMEM; goto put; }
        if (mmio_read(0xff0) != ABI4 || (mmio_read(0xff8) & 0xdf) != 0xdf ||
            mmio_read(WIN) != WINDOW_MAGIC || mmio_read(WIN+0x70) != 0x0010001f00001000ULL ||
            (mmio_read(WIN+8) >> 3) != 0) { rc = -ENODEV; goto unmap; }
        hpa = mmio_read(POLICY+16); payload_bytes = mmio_read(WIN+0x78);
        if (mmio_read(POLICY+24) != 34359738368ULL || !IS_ALIGNED(hpa, SZ_256M) ||
            hpa >= (1ULL<<52) || hpa+34359738368ULL > (1ULL<<52) ||
            region_intersects(hpa, 34359738368ULL, IORESOURCE_SYSTEM_RAM, IORES_DESC_NONE)
                != REGION_DISJOINT) { rc = -EBUSY; goto unmap; }
#endif
        rc = policy_ready();
        if (!rc) rc = misc_register(&window_device);
        if (!rc) return 0;
#ifdef CAPCXL_WINDOWS_TEST
        set_memory_wb((unsigned long)test_ram, SZ_128K/PAGE_SIZE);
        free_pages_exact(test_ram, SZ_128K);
#else
unmap:
        pci_iounmap(pdev, csr);
put:
        module_put(base_owner);
        pci_dev_put(pdev);
#endif
        return rc;
}
static void __exit windows_exit(void)
{
        // Live grant files pin the module; successful unload implies none.
        misc_deregister(&window_device);
#ifdef CAPCXL_WINDOWS_TEST
        set_memory_wb((unsigned long)test_ram, SZ_128K/PAGE_SIZE);
        free_pages_exact(test_ram, SZ_128K);
#else
        pci_iounmap(pdev, csr); module_put(base_owner); pci_dev_put(pdev);
#endif
}
module_init(windows_init);
module_exit(windows_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("CapCXL ABI-4 trusted-kernel native address windows; no LAM key transport");
