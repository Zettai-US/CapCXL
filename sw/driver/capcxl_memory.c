// SPDX-License-Identifier: GPL-2.0-only
/* CapCXL ABI 2/3: one native memory function, two protected DDR slices.
 * Built against the matching repository CXL stack, not arbitrary headers.
 */
#include <linux/module.h>
#include <linux/pci.h>
#include <linux/io.h>
#include <linux/sizes.h>
#include <linux/delay.h>
#include <linux/version.h>
#include "cxl.h"
#include "cxlmem.h"
#include "cxlpci.h"
#include "capcxl_policy.h"

/* Linux 7.0 moved the DVSEC definitions to the public PCI register header.
 * The previously validated 6.18 repository stack uses the older names.
 */
#if LINUX_VERSION_CODE >= KERNEL_VERSION(7, 0, 0)
#define CXL_DVSEC_PCIE_DEVICE PCI_DVSEC_CXL_DEVICE
#define CXL_DVSEC_CAP_OFFSET PCI_DVSEC_CXL_CAP
#define CXL_DVSEC_CTRL_OFFSET PCI_DVSEC_CXL_CTRL
#define CXL_DVSEC_MEM_CAPABLE PCI_DVSEC_CXL_MEM_CAPABLE
#define CXL_DVSEC_MEM_ENABLE PCI_DVSEC_CXL_MEM_ENABLE
#endif

#define CAPCXL_MAGIC_V2 0x43415043584c0002ULL
#define CAPCXL_MAGIC_V3 0x43415043584c0003ULL
#define CAPCXL_MAGIC_V4 0x43415043584c0004ULL
#define CAPCXL_ID_OFFSET 0x1c0ff0
#define CAPCXL_POLICY_OFFSET 0x1c3000
#define CAPCXL_POLICY_PAUSED BIT_ULL(0)
#define CAPCXL_POLICY_IDLE BIT_ULL(1)
#define CAPCXL_MEDIA_READY BIT_ULL(3)
#define CAPCXL_SAT_OFFSET 0x1c1000
#define CAPCXL_SAT_COUNT 256

static bool enable_memory;
module_param(enable_memory, bool, 0444);
MODULE_PARM_DESC(enable_memory, "Register native CXL memory; grants remain under privileged management control");

static bool trace_probe;
module_param(trace_probe, bool, 0444);
MODULE_PARM_DESC(trace_probe, "Log and briefly separate registration steps for bring-up diagnostics");

static void capcxl_probe_trace(struct pci_dev *pdev, const char *step)
{
        if (!trace_probe)
                return;
        dev_notice(&pdev->dev, "probe step: %s\n", step);
        msleep(100);
}

/* ABI 2 has management CSRs, not a CXL mailbox. Keep generic/raw mailbox
 * requests well-defined even when userspace sends an unsupported command.
 */
static int capcxl_no_mailbox(struct cxl_mailbox *mbox,
                           struct cxl_mbox_cmd *cmd)
{
        return -EOPNOTSUPP;
}

static int capcxl_read_bar(struct pci_dev *pdev, resource_size_t offset,
                          u64 *first, u64 *second)
{
        void __iomem *p;

        if (pci_resource_len(pdev, 0) < offset + 16)
                return -ENODEV;
        p = pci_iomap_range(pdev, 0, offset, 16);
        if (!p)
                return -ENOMEM;
        *first = readq(p);
        *second = readq(p + 8);
        pci_iounmap(pdev, p);
        return 0;
}

/* Read-only audit: never use the legacy CEU command port to authorize native
 * memory. No rejected payload access is issued as a hardware self-test.
 * The privileged policy tool must quiesce users before changing this state.
 */
static int capcxl_policy_snapshot(struct pci_dev *pdev,
                                  struct capcxl_policy_snapshot *s)
{
        void __iomem *bar;
        u64 before, after, meta, magic, caps, object_magic, object_status;
        u64 raw_bytes, payload_bytes, metadata_bytes, geometry;
        int attempt, i, rc;

        rc = capcxl_read_bar(pdev, CAPCXL_ID_OFFSET, &magic, &caps);
        if (rc)
                return rc;
        if ((magic != CAPCXL_MAGIC_V2 && magic != CAPCXL_MAGIC_V3 && magic != CAPCXL_MAGIC_V4) ||
            (caps & 0x1f) != 0x1f || ((magic == CAPCXL_MAGIC_V3 || magic == CAPCXL_MAGIC_V4) && !(caps & 0x40)) ||
            (magic == CAPCXL_MAGIC_V4 && !(caps & 0x80)))
                return -ENODEV;

        if (pci_channel_offline(pdev) ||
            pci_resource_len(pdev, 0) < CAPCXL_POLICY_OFFSET + 0x48)
                return -ENODEV;
        bar = pci_iomap_range(pdev, 0, CAPCXL_SAT_OFFSET, 0x2048);
        if (!bar)
                return -ENOMEM;
        for (attempt = 0; attempt < 3; attempt++) {
                memset(s, 0, sizeof(*s));
                s->abi = magic == CAPCXL_MAGIC_V4 ? 4 : (magic == CAPCXL_MAGIC_V3 ? 3 : 2);
                if (s->abi == 3 || s->abi == 4) {
                        rc = capcxl_read_bar(pdev, 0x1c0800, &object_magic, &object_status);
                        if (!rc)
                                rc = capcxl_read_bar(pdev, 0x1c0810, &raw_bytes, &payload_bytes);
                        if (!rc)
                                rc = capcxl_read_bar(pdev, 0x1c0820, &metadata_bytes, &geometry);
                        if (!rc)
                                rc = capcxl_read_bar(pdev, 0x1c08e0, &s->retired_page, &s->spare_page);
                        if (rc || object_magic != 0x434f424a00000001ULL ||
                            raw_bytes != 34359738368ULL || geometry != 0x01f0780000200400ULL) {
                                pci_iounmap(pdev, bar);
                                return rc ?: -EIO;
                        }
                        s->object_status = object_status;
                        s->payload_bytes = payload_bytes;
                        s->metadata_bytes = metadata_bytes;
                }
                before = readq(bar + 0x2000);
                s->capacity = readq(bar + 0x2008);
                s->hpa = readq(bar + 0x2010);
                s->size = readq(bar + 0x2018);
                for (i = 0; i < 4; i++)
                        s->cap[i] = readq(bar + 0x2020 + 8 * i);
                s->diagnostic = readq(bar + 0x2040);
                for (i = 0; i < CAPCXL_SAT_COUNT; i++) {
                        meta = readq(bar + 32 * i);
                        if (meta & BIT_ULL(28))
                                s->sat_live++;
                        /* All-ones is a failed MMIO read, never an empty slot. */
                        if (meta == ~0ULL) {
                                pci_iounmap(pdev, bar);
                                return -EIO;
                        }
                        if (i == CAPCXL_SAT_COUNT - 1)
                                s->sat_meta = meta;
                }
                s->sat_base = readq(bar + 32 * (CAPCXL_SAT_COUNT - 1) + 8);
                s->sat_size = readq(bar + 32 * (CAPCXL_SAT_COUNT - 1) + 16);
                after = readq(bar + 0x2000);
                /* Idle may toggle during legal active traffic. */
                if ((before & ~2ULL) == (after & ~2ULL)) {
                        s->status = after;
                        pci_iounmap(pdev, bar);
                        return 0;
                }
        }
        pci_iounmap(pdev, bar);
        return -EAGAIN;
}

static ssize_t ceu_check_show(struct device *dev,
                             struct device_attribute *attr, char *buf)
{
        struct capcxl_policy_snapshot s;
        enum capcxl_policy_check check;
        const char *name;
        int rc = capcxl_policy_snapshot(to_pci_dev(dev), &s);

        if (rc)
                return rc;
        check = capcxl_check_policy(&s);
        name = check == CAPCXL_CHECK_READY ? "ready" :
               check == CAPCXL_CHECK_DISARMED ? "disarmed" :
               check == CAPCXL_CHECK_PAUSED ? "paused" : "invalid";
        if (s.abi == 3 || s.abi == 4)
                return sysfs_emit(buf,
                        "{\"abi\":%u,\"scope\":\"%s\",\"state\":\"%s\",\"status\":%llu,\"hpa\":%llu,\"bytes\":%llu,\"raw_bytes\":%llu,\"hdm_bytes\":%llu,\"metadata_bytes\":%llu,\"object_status\":%llu,\"retired_dpa_page\":%llu,\"spare_dpa_page\":%llu,\"sat_live\":%u,\"pointer_tags\":false}\n",
                        s.abi, s.abi == 4 ? "mapping_windows_backing" : "object_directory",
                        name, s.status, s.hpa, s.payload_bytes, s.capacity, s.size,
                        s.metadata_bytes, s.object_status, s.retired_page, s.spare_page, s.sat_live);
        return sysfs_emit(buf,
                "{\"abi\":2,\"scope\":\"context_range\",\"state\":\"%s\",\"status\":%llu,\"hpa\":%llu,\"bytes\":%llu,\"sat_live\":%u,\"pointer_tags\":false}\n",
                name, s.status, s.hpa, s.size, s.sat_live);
}
static DEVICE_ATTR(ceu_check, 0400, ceu_check_show, NULL);
static struct attribute *capcxl_attrs[] = { &dev_attr_ceu_check.attr, NULL };
ATTRIBUTE_GROUPS(capcxl);

static void capcxl_release_management(void *arg)
{
        struct pci_dev *pf1 = arg;

        pci_disable_device(pf1);
        pci_dev_put(pf1);
}

static int capcxl_enable_management(struct pci_dev *pdev)
{
        struct pci_dev *pf1;
        int rc;

        pf1 = pci_get_slot(pdev->bus, PCI_DEVFN(PCI_SLOT(pdev->devfn), 1));
        if (!pf1)
                return -ENODEV;
        if (pf1->vendor != pdev->vendor || pf1->device != pdev->device ||
            pf1->revision != 3 || pf1->class != 0x120000) {
                pci_dev_put(pf1);
                return -ENODEV;
        }
        rc = pci_enable_device_mem(pf1);
        if (rc) {
                pci_dev_put(pf1);
                return rc;
        }
        return devm_add_action_or_reset(&pdev->dev, capcxl_release_management, pf1);
}

static int capcxl_memory_probe(struct pci_dev *pdev, const struct pci_device_id *id)
{
        struct cxl_memdev_state *mds;
        struct cxl_dev_state *cxlds;
        struct cxl_memdev *memdev;
        struct cxl_dpa_info info = {};
        struct cxl_dport *dport = NULL;
        struct cxl_port *port;
        u64 magic, caps, status, capacity;
        u16 cap, control, lock;
        struct capcxl_policy_snapshot policy;
        int rc, dvsec;

        if (PCI_FUNC(pdev->devfn) != 0 || pdev->revision != 3)
                return -ENODEV;
        capcxl_probe_trace(pdev, "enable PCI function");
        rc = pcim_enable_device(pdev);
        if (rc)
                return rc;
        capcxl_probe_trace(pdev, "read ABI identity");
        rc = capcxl_read_bar(pdev, CAPCXL_ID_OFFSET, &magic, &caps);
        if (rc)
                return rc;
        if ((magic != CAPCXL_MAGIC_V2 && magic != CAPCXL_MAGIC_V3 && magic != CAPCXL_MAGIC_V4) ||
            (caps & 0x1f) != 0x1f || ((magic == CAPCXL_MAGIC_V3 || magic == CAPCXL_MAGIC_V4) && !(caps & 0x40)) ||
            (magic == CAPCXL_MAGIC_V4 && !(caps & 0x80)))
                return dev_err_probe(&pdev->dev, -ENODEV, "native CapCXL identity not verified\n");
        capcxl_probe_trace(pdev, "enable management function");
        rc = capcxl_enable_management(pdev);
        if (rc)
                return dev_err_probe(&pdev->dev, rc, "matching management function unavailable\n");
        if (!enable_memory) {
                dev_info(&pdev->dev, "CapCXL ABI %u verified; control access only\n",
                         magic == CAPCXL_MAGIC_V4 ? 4 : (magic == CAPCXL_MAGIC_V3 ? 3 : 2));
                return 0;
        }
        capcxl_probe_trace(pdev, "read media status and capacity");
        rc = capcxl_read_bar(pdev, CAPCXL_POLICY_OFFSET, &status, &capacity);
        if (rc)
                return rc;
        if (!(status & CAPCXL_MEDIA_READY))
                return dev_err_probe(&pdev->dev, -EBUSY, "both DDR slices must be calibrated and initialized\n");
        if ((status & (CAPCXL_POLICY_PAUSED | CAPCXL_POLICY_IDLE)) !=
            (CAPCXL_POLICY_PAUSED | CAPCXL_POLICY_IDLE))
                return dev_err_probe(&pdev->dev, -EBUSY, "pause and drain policy admission before registration\n");
        capcxl_probe_trace(pdev, "verify disarmed SAT/CEU and both DDR channels");
        rc = capcxl_policy_snapshot(pdev, &policy);
        if (rc)
                return dev_err_probe(&pdev->dev, rc, "SAT/CEU snapshot unavailable\n");
        if (capcxl_check_policy(&policy) != CAPCXL_CHECK_DISARMED)
                return dev_err_probe(&pdev->dev, -EPERM,
                        "SAT/CEU must be disarmed and DDR ready before memory registration\n");
        if (!capacity || capacity > 32ULL * SZ_1G || !IS_ALIGNED(capacity, SZ_256M))
                return dev_err_probe(&pdev->dev, -EINVAL, "invalid hardware capacity %#llx\n", capacity);

        /* The matching core explicitly supports RCiEP endpoints aliased to a
         * firmware VH dport. Requiring dport->rch would reject that supported
         * topology. Require a real enumerated parent, retaining all normal
         * region/CFMWS checks. Never synthesize an HPA window or force commit.
         */
        capcxl_probe_trace(pdev, "find firmware CXL parent");
        port = cxl_pci_find_port(pdev, &dport);
        if (!port)
                return -EPROBE_DEFER;
        if (!dport) {
                put_device(&port->dev);
                return -ENODEV;
        }
        dev_info(&pdev->dev, "firmware CXL parent %s target %d (rch=%d, RCiEP=%d)\n",
                 dev_name(&port->dev), dport->port_id, dport->rch,
                 pci_pcie_type(pdev) == PCI_EXP_TYPE_RC_END);
        put_device(&port->dev);

        capcxl_probe_trace(pdev, "locate Device DVSEC");
        dvsec = pci_find_dvsec_capability(pdev, PCI_VENDOR_ID_CXL, CXL_DVSEC_PCIE_DEVICE);
        if (!dvsec)
                return dev_err_probe(&pdev->dev, -ENODEV, "native Device DVSEC missing\n");
        capcxl_probe_trace(pdev, "read Device DVSEC controls");
        if (pci_read_config_word(pdev, dvsec + CXL_DVSEC_CAP_OFFSET, &cap) ||
            pci_read_config_word(pdev, dvsec + CXL_DVSEC_CTRL_OFFSET, &control) ||
            pci_read_config_word(pdev, dvsec + 0x14, &lock))
                return -EIO;
        if (!(cap & CXL_DVSEC_MEM_CAPABLE) || (cap & BIT(0)))
                return dev_err_probe(&pdev->dev, -ENODEV, "device is not native memory-only CXL\n");
        if (!(control & CXL_DVSEC_MEM_ENABLE)) {
                if (lock & BIT(0))
                        return dev_err_probe(&pdev->dev, -EPERM, "firmware locked Mem Enable off; a firmware fix is required\n");
                capcxl_probe_trace(pdev, "set Mem Enable");
                rc = pci_write_config_word(pdev, dvsec + CXL_DVSEC_CTRL_OFFSET,
                                           control | CXL_DVSEC_MEM_ENABLE);
                if (rc || pci_read_config_word(pdev, dvsec + CXL_DVSEC_CTRL_OFFSET, &control) ||
                    !(control & CXL_DVSEC_MEM_ENABLE))
                        return dev_err_probe(&pdev->dev, -EIO, "Mem Enable did not latch\n");
        }
        capcxl_probe_trace(pdev, "allocate memory-device state");
        mds = cxl_memdev_state_create(&pdev->dev);
        if (IS_ERR(mds))
                return PTR_ERR(mds);
        cxlds = &mds->cxlds;
        capcxl_probe_trace(pdev, "initialize software mailbox");
        rc = cxl_mailbox_init(&cxlds->cxl_mbox, &pdev->dev);
        if (rc)
                return rc;
        cxlds->cxl_mbox.mbox_send = capcxl_no_mailbox;
        cxlds->serial = pci_get_dsn(pdev);
        cxlds->cxl_dvsec = dvsec;
        cxlds->type = CXL_DEVTYPE_CLASSMEM;
        cxlds->rcd = pci_pcie_type(pdev) == PCI_EXP_TYPE_RC_END;
#if LINUX_VERSION_CODE < KERNEL_VERSION(7, 0, 0)
        /* Legacy repository-only field; the upstream class-memory path
         * already uses real host-only component HDM decoders.
         */
        cxlds->hostonly_hdm_decoder = true;
#endif
        capcxl_probe_trace(pdev, "locate component registers");
        rc = cxl_find_regblock(pdev, CXL_REGLOC_RBI_COMPONENT, &cxlds->reg_map);
        if (rc)
                return rc;
        capcxl_probe_trace(pdev, "probe component register capabilities");
        rc = cxl_setup_regs(&cxlds->reg_map);
        if (rc || !cxlds->reg_map.component_map.hdm_decoder.valid)
                return dev_err_probe(&pdev->dev, rc ?: -ENODEV, "native HDM registers missing\n");
        cxlds->reg_map.host = &pdev->dev;
        mds->total_bytes = capacity;
        mds->volatile_only_bytes = capacity;
        mds->active_volatile_bytes = capacity;
        /* cxl_mem_dpa_fetch deliberately returns zero capacity unless media
         * readiness is already established. Both real DDR statuses were
         * checked above, before declaring the volatile partition usable.
         */
        cxlds->media_ready = true;
        capcxl_probe_trace(pdev, "derive DPA capacity");
        rc = cxl_mem_dpa_fetch(mds, &info);
        if (rc)
                return rc;
        if (info.size != capacity)
                return dev_err_probe(&pdev->dev, -EIO, "DPA capacity differs from hardware\n");
        capcxl_probe_trace(pdev, "set up DPA resources");
        rc = cxl_dpa_setup(cxlds, &info);
        if (rc)
                return rc;
        pci_set_drvdata(pdev, cxlds);
        capcxl_probe_trace(pdev, "register memory device with CXL core");
#if LINUX_VERSION_CODE >= KERNEL_VERSION(7, 0, 0)
        memdev = devm_cxl_add_memdev(cxlds, NULL);
#else
        memdev = devm_cxl_add_memdev(&pdev->dev, cxlds);
#endif
        if (IS_ERR(memdev))
                return PTR_ERR(memdev);
        dev_info(&pdev->dev, "CapCXL mem%d registered: %#llx bytes, SAT/CEU admission paused; HPA assigned by CXL region framework\n",
                 memdev->id, capacity);
        return 0;
}

static const struct pci_device_id capcxl_memory_ids[] = {
        { PCI_DEVICE(0x8086, 0x0ddb), .class = 0x050210, .class_mask = 0xffffff },
        { }
};
MODULE_DEVICE_TABLE(pci, capcxl_memory_ids);
static struct pci_driver capcxl_memory_driver = {
        .name = "capcxl_memory",
        .id_table = capcxl_memory_ids,
        .probe = capcxl_memory_probe,
        .dev_groups = capcxl_groups,
};
module_pci_driver(capcxl_memory_driver);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("CapCXL native memory ABI 2/3 with SAT, context CEU and object-directory policy");
MODULE_IMPORT_NS("CXL");
