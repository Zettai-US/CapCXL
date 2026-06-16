from pathlib import Path


bench = Path(
    "/root/CapCXL/vip_work/examples/sverilog/cxl_subsystem_svt/"
    "tb_cxl_subsystem_uvm_x8x8_two_env"
)

mk = bench / "Makefile"
text = mk.read_text()
text = text.replace("tb_cxl_subsystem_uvm_basic_sys", "tb_cxl_subsystem_uvm_x8x8_two_env")
if "cxl_x8x8_two_env_smoke" not in text:
    text = text.replace(
        "scenario_list        = ",
        "scenario_list        = cxl_x8x8_two_env_smoke ",
        1,
    )
    text = text.replace(
        "Valid scenarios are:  all ",
        "Valid scenarios are:  all cxl_x8x8_two_env_smoke ",
    )
if "all : cxl_x8x8_two_env_smoke" not in text:
    text = text.replace("all : ", "all : cxl_x8x8_two_env_smoke ", 1)
if "\ncxl_x8x8_two_env_smoke cxl_arb_mux_io_cm_l1_entry_exit " not in text:
    text = text.replace(
        "\ncxl_arb_mux_io_cm_l1_entry_exit ",
        "\ncxl_x8x8_two_env_smoke cxl_arb_mux_io_cm_l1_entry_exit ",
        1,
    )
mk.write_text(text)

defs = bench / "env" / "svt_cxl_subsystem_user_defines.svi"
text = defs.read_text()
insert = """`ifndef SNPS_CXL_MULTI_LINK_ENV
  `define SNPS_CXL_MULTI_LINK_ENV
`endif
`ifndef SVT_CXL_SUBSYSTEM_ENABLE_EXPERIMENTAL_2X8_TOPOLOGY
  `define SVT_CXL_SUBSYSTEM_ENABLE_EXPERIMENTAL_2X8_TOPOLOGY
`endif
"""
if "SVT_CXL_SUBSYSTEM_ENABLE_EXPERIMENTAL_2X8_TOPOLOGY" not in text:
    text = text.replace(
        "`ifndef SVT_CXL_SUBSYSTEM_TEST_TIMEOUT\n",
        insert + "\n`ifndef SVT_CXL_SUBSYSTEM_TEST_TIMEOUT\n",
        1,
    )
defs.write_text(text)

testlist = bench / "env" / "cxl_io_testlist.svi"
text = testlist.read_text()
line = '`include "ts.cxl_x8x8_two_env_smoke.sv"\n'
if line not in text:
    text = text.replace(
        '`include "ts.cxl_io_random_mem_wr_rd.sv"\n',
        line + '`include "ts.cxl_io_random_mem_wr_rd.sv"\n',
        1,
    )
testlist.write_text(text)
