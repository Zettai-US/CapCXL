from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).with_name("check_cfg_digest_boundary_clocks.tcl")
HARNESS = r'''
proc load_package args {}
proc project_open args {}
proc create_timing_netlist args {}
proc read_sdc args {}
proc update_timing_netlist args {}
proc delete_timing_netlist args {}
proc project_close args {}
proc foreach_in_collection {var collection body} {uplevel 1 [list foreach $var $collection $body]}
set mode [lindex $argv 3]
set aliases {}
for {set bit 0} {$bit < 1046} {incr bit} {lappend aliases "dut|u_rnr_cxl_ehp_wrapper|node\[$bit\]"}
set regs {}
foreach alias $aliases {lappend regs $alias "${alias}~SynDup"}
if {$mode eq "missing"} {set regs [lrange $regs 2 end]}
proc get_registers args {return $::regs}
proc get_register_info args {return [lindex $args end]}
proc get_collection_size value {return [llength $value]}
proc get_clocks args {
    set reg [lindex $args end]
    if {$::mode eq "ambiguous" && $reg eq [lindex $::regs 0]} {return {hip other}}
    if {$::mode eq "bad_copy" && $reg eq [lindex $::regs 1]} {return slow}
    return hip
}
proc get_clock_info {option clock} {
    if {$option eq "-name"} {return $clock}
    return 2.222
}
set quartus(args) [list project revision [lindex $argv 1] [lindex $argv 2]]
source [lindex $argv 0]
'''


@unittest.skipUnless(shutil.which("tclsh"), "Tcl runtime unavailable")
class DigestBoundaryClockGateTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        result = subprocess.run(["tclsh"], input="puts [package vcompare [info tclversion] 8.6]\n",
                                capture_output=True, text=True, check=True)
        if int(result.stdout.strip()) < 0:
            raise unittest.SkipTest("Tcl 8.6+ required, matching Quartus")

    def run_gate(self, mode):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            harness, candidates, output = [root / name for name in ("harness.tcl", "in.tsv", "out.tsv")]
            harness.write_text(HARNESS)
            candidates.write_text("rtl_alias\tclock_domain\tperiod_ns\n" + "".join(
                f"dut|u_rnr_cxl_ehp_wrapper|node[{bit}]\thip\t2.222\n" for bit in range(1046)))
            result = subprocess.run(["tclsh", str(harness), str(SCRIPT), str(candidates), str(output), mode],
                                    capture_output=True, text=True)
            return result, output.read_text() if output.exists() else ""

    def test_all_physical_copies_are_qualified(self):
        result, output = self.run_gate("ok")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(output.splitlines()), 1 + 2 * 1046)
        self.assertIn("~SynDup", output)

    def test_missing_alias_is_rejected(self):
        result, _ = self.run_gate("missing")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("missing fitted digest boundary", result.stderr)

    def test_bad_duplicate_clock_is_rejected(self):
        result, _ = self.run_gate("bad_copy")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("digest clock mismatch", result.stderr)

    def test_ambiguous_clock_is_rejected(self):
        result, _ = self.run_gate("ambiguous")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("ambiguous digest clock", result.stderr)


if __name__ == "__main__":
    unittest.main()
