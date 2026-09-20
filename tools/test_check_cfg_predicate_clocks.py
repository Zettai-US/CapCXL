from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


HARNESS = r'''
proc load_package args {}
proc project_open args {}
proc project_close args {}
proc create_timing_netlist args {}
proc delete_timing_netlist args {}
proc update_timing_netlist args {}
proc read_sdc args {uplevel 1 {set output vendor; set project vendor; set revision vendor}}
proc foreach_in_collection {var collection body} {uplevel 1 [list foreach $var $collection $body]}
proc get_collection_size x {llength $x}
proc get_cells args {
    if {[lsearch -exact $args -compatibility_mode] < 0} {error "full-path wildcard requires compatibility mode"}
    return {p0 p1 p2 p3}
}
proc get_cell_info {option cell} {
    if {$option eq "-name"} {return "dut|gti1|$cell~0"}
    if {$option eq "-wysiwyg_type"} {return tennm_lcell_comb}
    if {$option eq "-out_pins"} {return [list $cell]}
    error "unexpected cell query"
}
proc get_node_info {option node} {
    if {$option eq "-name"} {return "dut|gti1|$node~0|combout"}
    if {$option eq "-type"} {return [expr {[string match p* $node] ? "pin" : "reg"}]}
    error "unexpected query"
}
proc get_fanins args {
    if {$::scenario eq "empty"} {return {}}
    return [list r[lindex $args end]]
}
proc get_clocks args {
    if {$::scenario eq "ambiguous"} {return {cam hip}}
    if {$::scenario eq "unknown"} {return {}}
    return {cam}
}
proc get_clock_info {option clock} {
    if {$option eq "-name"} {return [expr {$::scenario eq "wrong" ? "hip" : "cam"}]}
    return 6.666
}
set scenario [lindex $argv 3]
set quartus(args) [list project revision [lindex $argv 1] [lindex $argv 2]]
source [lindex $argv 0]
'''


@unittest.skipUnless(shutil.which("tclsh"), "Tcl unavailable")
class PredicateClocksTest(unittest.TestCase):
    def run_case(self, scenario):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            harness, candidates, output = [root / n for n in ("harness.tcl", "input.tsv", "output.tsv")]
            harness.write_text(HARNESS)
            candidates.write_text("rtl_alias\tkind\tclock_domain\tperiod_ns\n" + "".join(
                f"dut|gti1|p{i}\tcomb\tcam\t6.666\n" for i in range(4)))
            result = subprocess.run(["tclsh", str(harness),
                str(Path(__file__).with_name("check_cfg_predicate_clocks.tcl")),
                str(candidates), str(output), scenario], capture_output=True, text=True)
            return result

    def test_single_cam_clock(self):
        result = self.run_case("good")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("PASS: four predicate aliases", result.stdout)

    def test_wrong_clock(self):
        result = self.run_case("wrong")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("clock mismatch", result.stderr)

    def test_empty_cone(self):
        result = self.run_case("empty")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("no resolved predicate fanins", result.stderr)

    def test_unknown_or_ambiguous_clocks(self):
        for scenario in ("unknown", "ambiguous"):
            with self.subTest(scenario=scenario):
                result = self.run_case(scenario)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("unqualified predicate fanin", result.stderr)


if __name__ == "__main__":
    unittest.main()
