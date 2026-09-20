"""Exercise the read-only inventory's output contract without Quartus."""
import csv
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("inventory_cfg_digest_boundary.tcl")
MOCK = r"""
proc load_package args {}
proc project_open args {}
proc project_close args {}
proc create_timing_netlist args {}
proc read_sdc args {}
proc update_timing_netlist args {}
proc delete_timing_netlist args {}
proc foreach_in_collection {var values body} {
    uplevel 1 [list foreach $var $values $body]
}
proc get_registers args {
    set result {}
    foreach name {{rx_st0_empty[0]} {rx_st0_empty[1]} {rx_st0_empty[2]} rx_st0_eop rx_st0_dvalid rx_st0_hvalid} {
        if {$name ne $::env(OMIT)} {
            lappend result "top|u_rnr_cxl_ehp_wrapper|$name"
        }
    }
    if {$::env(OMIT) ne "rx_st0_eop"} {
        lappend result {top|u_rnr_cxl_ehp_wrapper|rx_st0_eop~SynDup}
    }
    return $result
}
proc get_register_info {flag node} {return $node}
proc get_node_info {flag node} {
    if {$flag eq "-type"} {return reg}
    return $node
}
proc get_clocks args {return {hip_clk}}
proc get_clock_info {flag node} {
    if {$flag eq "-period"} {return 2.5}
    return hip_clk
}
proc get_fanins args {return {{top|u_unpack|dw_pos_r[0]}}}
proc get_collection_size values {return [llength $values]}
set quartus(args) [list project revision $::env(OUTPUT)]
if {[catch {source $::env(SCRIPT)} message]} {
    puts stderr $message
    exit 1
}
"""


@unittest.skipUnless(shutil.which("tclsh"), "tclsh unavailable")
class InventoryTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = subprocess.run(["tclsh"], input="puts [package vcompare [info tclversion] 8.6]\n",
                                capture_output=True, text=True, timeout=10, check=True)
        if int(result.stdout.strip()) < 0:
            raise unittest.SkipTest("Tcl 8.6+ required, matching Quartus")

    def run_inventory(self, folder, omit=""):
        import os
        env = dict(os.environ, SCRIPT=str(SCRIPT), OUTPUT=str(folder / "out"), OMIT=omit)
        return subprocess.run(["tclsh"], input=MOCK, text=True,
                              capture_output=True, env=env, timeout=10)

    def test_preserves_physical_copies_and_clock(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            result = self.run_inventory(folder)
            self.assertEqual(result.returncode, 0, result.stderr)
            with (folder / "out.registers.tsv").open() as source:
                rows = list(csv.DictReader(source, delimiter="\t"))
            self.assertEqual(len(rows), 7)
            self.assertTrue(rows[-1]["physical_register"].endswith("~SynDup"))
            self.assertTrue(rows[-1]["rtl_alias"].endswith("rx_st0_eop"))
            self.assertEqual(rows[-1]["clock_domain"], "hip_clk")
            self.assertIn("digest_contract_proven=false", (folder / "out.complete").read_text())

    def test_each_required_rx0_seed_is_mandatory(self):
        for omit in ["rx_st0_empty[0]", "rx_st0_empty[1]", "rx_st0_empty[2]",
                     "rx_st0_dvalid", "rx_st0_hvalid", "rx_st0_eop"]:
            with self.subTest(omit=omit), tempfile.TemporaryDirectory() as tmp:
                folder = Path(tmp)
                result = self.run_inventory(folder, omit)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("missing native RX0 seed", result.stderr)
                self.assertFalse((folder / "out.complete").exists())

    def test_rejects_existing_evidence(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            self.assertEqual(self.run_inventory(folder).returncode, 0)
            before = (folder / "out.edges.tsv").read_bytes()
            result = self.run_inventory(folder)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("refusing to overwrite", result.stderr)
            self.assertEqual((folder / "out.edges.tsv").read_bytes(), before)


if __name__ == "__main__":
    unittest.main()
