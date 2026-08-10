#!/usr/bin/env python3
"""Import the proven 256-bit CXL PIO source set used by cxl_t2_dual_port_cc."""

from __future__ import annotations

import argparse
import pathlib
import shutil


ROOT = pathlib.Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = pathlib.Path(
    "/root/cxl_t2_dual_port_cc/hardware_test_design/common/cxl_pio"
)
DEST = ROOT / "rtl" / "cxl_pio" / "generated"
LOCAL_TOP = ROOT / "rtl" / "cxl_pio" / "capcxl_cxl_pio_ed_top.sv"

PIO_FILES = (
    "intel_cxl_pio_parameters.sv",
    "pcie_ed_altera_avalon_sc_fifo_1931_vhmcgqy.v",
    "pcie_ed_altera_avalon_st_pipeline_stage_1920_zterisq.sv",
    "pcie_ed_altera_merlin_burst_adapter_1922_tsepz7q.sv",
    "pcie_ed_altera_merlin_burst_adapter_altera_avalon_st_pipeline_stage_1922_pev47ty.v",
    "pcie_ed_altera_merlin_demultiplexer_1921_s5kn7vi.sv",
    "pcie_ed_altera_merlin_master_agent_191_mpbm6tq.sv",
    "pcie_ed_altera_merlin_master_translator_191_g7h47bq.sv",
    "pcie_ed_altera_merlin_multiplexer_1921_5zcdh2i.sv",
    "pcie_ed_altera_merlin_multiplexer_1921_zxmqgaq.sv",
    "pcie_ed_altera_merlin_router_1921_6kkcoeq.sv",
    "pcie_ed_altera_merlin_router_1921_sv2vwxi.sv",
    "pcie_ed_altera_merlin_slave_agent_191_ncfkfri.sv",
    "pcie_ed_altera_merlin_slave_translator_191_x56fcki.sv",
    "intel_pcie_reset_sync.v",
    "intel_std_synchronizer_nocut.v",
    "intel_pcie_bam_v2.sv",
    "intel_pcie_bam_v2_avmm_intf.sv",
    "intel_pcie_bam_v2_avst_intf.sv",
    "intel_pcie_bam_v2_cpl.sv",
    "intel_pcie_bam_v2_fifos.sv",
    "intel_pcie_bam_v2_rw.sv",
    "intel_pcie_bam_v2_sch_intf.sv",
    "intel_cxl_pio.sv",
    "intel_cxl_aer.sv",
    "intel_cxl_bam_v2_crdt_intf.sv",
    "intel_cxl_default_config.sv",
    "intel_cxl_pf_checker.sv",
    "intel_pcie_bam_v2_hwtcl.sv",
    "pcie_ed_pio0.v",
    "pcie_ed.v",
    "intel_cxl_tx_crdt_intf.sv",
)


def import_sources(source: pathlib.Path) -> None:
    missing = [name for name in (*PIO_FILES, "intel_cxl_pio_ed_top.sv")
               if not (source / name).is_file()]
    if missing:
        raise SystemExit(f"missing PIO source files: {', '.join(missing)}")

    DEST.mkdir(parents=True, exist_ok=True)
    for name in PIO_FILES:
        shutil.copyfile(source / name, DEST / name)

    top = (source / "intel_cxl_pio_ed_top.sv").read_text()
    old_decl = "module intel_cxl_pio_ed_top"
    if top.count(old_decl) != 1:
        raise SystemExit("unexpected intel_cxl_pio_ed_top module declaration")
    top = top.replace(old_decl, "module capcxl_cxl_pio_ed_top", 1)
    top = top.replace(
        "endmodule //intel_cxl_pio_ed_top",
        "endmodule // capcxl_cxl_pio_ed_top",
        1,
    )
    old_pf = "assign pio_rx_pfnum \t= 2'h1;//2'b0;"
    if top.count(old_pf) != 1:
        raise SystemExit("unexpected PIO completion PF assignment")
    top = top.replace(
        old_pf,
        "assign pio_rx_pfnum = 2'h0; // CapCXL private BAR belongs to PF0",
        1,
    )
    protected = top.find("`ifdef QUESTA_INTEL_OEM")
    if protected >= 0:
        top = top[:protected]
    LOCAL_TOP.parent.mkdir(parents=True, exist_ok=True)
    LOCAL_TOP.write_text(top.rstrip() + "\n")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--source",
        type=pathlib.Path,
        default=DEFAULT_SOURCE,
        help="directory containing the enumerating reference CXL PIO source set",
    )
    args = parser.parse_args()
    import_sources(args.source.resolve())
    print(f"Imported {len(PIO_FILES) + 1} PIO files from {args.source}")


if __name__ == "__main__":
    main()
