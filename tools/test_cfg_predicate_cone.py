from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from summarize_cfg_predicate_cone import summarize


HARNESS = r'''
proc load_package args {}
proc project_open args {}
proc project_close args {}
proc create_timing_netlist args {}
proc delete_timing_netlist args {}
proc update_timing_netlist args {}
proc read_sdc args {uplevel 1 {set output vendor; set project vendor; set revision vendor}}
proc foreach_in_collection {var collection body} {uplevel 1 [list foreach $var $collection $body]}
proc get_nodes args {return {seed other}}
set names [dict create seed {dut|gti1|pp_qc_hdr[135]} other {dut|gti1|pp_qc_hdr[134]} \
    dp {dut|gti1|pp_qc_hdr[135]|d} clr {dut|gti1|pp_qc_hdr[135]|sclr} \
    out dut|lut|combout a dut|lut|dataa b dut|lut|datab \
    length {dut|gti1|tlp_length_cnt_q[0]} eop dut|cmb_rx_eop reset dut|reset]
set types [dict create seed reg other reg dp pin clr pin out pin a pin b pin length reg eop reg reset reg]
set arcs [dict create seed {dp clr} dp {out} clr {reset} out {a b} a {length missing} b {eop}]
proc get_node_info {option node} {
    if {$option eq "-name"} {return [dict get $::names $node]}
    if {$option eq "-type"} {return [dict get $::types $node]}
    if {$option eq "-cell"} {return [expr {$node in {out a b} ? "lut" : "ff"}]}
    if {$option eq "-synch_edges"} {
        if {$node in {length eop reset other}} {error "crossed a register boundary"}
        if {[dict exists $::arcs $node]} {
            set result {}; foreach src [dict get $::arcs $node] {lappend result $src,$node}; return $result
        }
        return {}
    }
    error "unexpected query"
}
proc get_cell_info {option cell} {
    if {$option eq "-name"} {return dut|$cell}
    if {$option eq "-wysiwyg_type"} {return [expr {$cell eq "lut" ? "tennm_lcell_comb" : "tennm_ff"}]}
    error "unexpected cell query"
}
proc get_edge_info {option edge} {
    if {$option eq "-src"} {return [lindex [split $edge ,] 0]}
    if {$option eq "-is_disabled"} {return [string match missing,* $edge]}
    if {$option eq "-type"} {return synchronous}
    error "unexpected edge query"
}
proc get_clocks args {return {cam_clk}}
proc get_clock_info {option clock} {return [expr {$option eq "-name" ? "cam_clk" : "6.666"}]}
set quartus(args) [list project revision [lindex $argv 1]]
source [lindex $argv 0]
'''


@unittest.skipUnless(shutil.which("tclsh"), "Tcl unavailable")
class PredicateConeTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.prefix = Path(self.tmp.name) / "cone"
        self.harness = self.prefix.parent / "harness.tcl"
        self.harness.write_text(HARNESS)
        self.command = ["tclsh", str(self.harness),
                        str(Path(__file__).with_name("inventory_cfg_predicate_cone.tcl")),
                        str(self.prefix)]
        result = subprocess.run(self.command, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_separates_control_and_data_stops_at_registers(self):
        result = summarize(self.prefix)
        self.assertEqual(result["status"], "connectivity_only_not_error_predicate")
        self.assertEqual(result["disabled_edges_not_traversed"], 1)
        self.assertEqual(result["separate_register_control_pins"], ["dut|gti1|pp_qc_hdr[135]|sclr"])
        self.assertEqual(len(result["branches"]), 2)
        boundaries = [r["name"] for b in result["branches"] for r in b["boundaries"]]
        self.assertEqual(set(boundaries), {"dut|gti1|tlp_length_cnt_q[0]", "dut|cmb_rx_eop"})
        self.assertNotIn("dut|reset", boundaries)

    def test_refuses_overwrite(self):
        result = subprocess.run(self.command, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("refusing to overwrite evidence", result.stderr)

    def test_same_named_feedback_register_is_not_second_seed(self):
        modified = HARNESS.replace(
            'set quartus(args)',
            'dict set names feedback {dut|gti1|pp_qc_hdr[135]}\n'
            'dict set types feedback reg\n'
            'dict set arcs a {feedback missing}\nset quartus(args)')
        self.harness.write_text(modified)
        prefix = self.prefix.parent / "feedback"
        result = subprocess.run(self.command[:-1] + [str(prefix)],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        summary = summarize(prefix)
        self.assertTrue(any(r["name"] == "dut|gti1|pp_qc_hdr[135]"
                            for b in summary["branches"] for r in b["boundaries"]))

    def test_requires_receipt(self):
        Path(str(self.prefix) + ".complete").unlink()
        with self.assertRaises(FileNotFoundError):
            summarize(self.prefix)

    def test_rejects_count_mismatch(self):
        path = Path(str(self.prefix) + ".nodes.tsv")
        with path.open("a") as stream:
            stream.write(path.read_text().splitlines()[1] + "\n")
        with self.assertRaisesRegex(ValueError, "duplicate nodes or receipt count mismatch"):
            summarize(self.prefix)

    def test_rejects_missing_enabled_source(self):
        path = Path(str(self.prefix) + ".edges.tsv")
        path.write_text(path.read_text().replace("missing\ta\tsynchronous\t1", "missing\ta\tsynchronous\t0"))
        with self.assertRaisesRegex(ValueError, "unresolved enabled edge"):
            summarize(self.prefix)

    def test_rejects_unknown_edge_state(self):
        path = Path(str(self.prefix) + ".edges.tsv")
        path.write_text(path.read_text().replace("missing\ta\tsynchronous\t1", "missing\ta\tsynchronous\tx"))
        with self.assertRaisesRegex(ValueError, "unknown edge enable state"):
            summarize(self.prefix)


if __name__ == "__main__":
    unittest.main()
