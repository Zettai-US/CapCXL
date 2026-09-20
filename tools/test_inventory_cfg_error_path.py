from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


@unittest.skipUnless(shutil.which("tclsh"), "Tcl unavailable")
class ErrorInventoryTest(unittest.TestCase):
    def test_clock_unknown_and_empty_edges_are_not_qualified(self):
        script = Path(__file__).with_name("inventory_cfg_error_path.tcl")
        with tempfile.TemporaryDirectory() as directory:
            prefix = Path(directory) / "evidence"
            harness = Path(directory) / "test.tcl"
            harness.write_text(r'''
proc load_package args {}
proc project_open args {set ::opened $args}
proc project_close args {}
proc create_timing_netlist args {}
proc delete_timing_netlist args {}
proc update_timing_netlist args {}
proc read_sdc args {uplevel 1 {set output vendor; set project vendor; set revision vendor}}
proc foreach_in_collection {var collection body} {uplevel 1 [list foreach $var $collection $body]}
proc get_collection_size x {llength $x}
proc get_registers args {
    if {[lindex $args end] eq {*|pdecode1|p_slcfgwr1}} {return {dut|pdecode1|p_slcfgwr1}}
    if {[lindex $args end] eq {*|gtihq1|hq_hdrout*_i*}} {
        return {{dut|gtihq1|hq_hdrout0_i[135]} {dut|gtihq1|hq_hdrout1_i[135]~SynDup} {dut|gtihq1|hq_hdrout1_i[134]}}
    }
    if {[lindex $args end] eq {*|gti1|pp_qc_hdr*}} {
        return {{dut|gti1|pp_qc_hdr[135]} {dut|gti1|pp_qc_hdr[134]}}
    }
    return {}
}
proc get_register_info args {lindex $args end}
proc get_clocks args {return {}}
proc get_fanins args {return {}}
proc get_fanouts args {return {}}
set quartus(args) [list project revision [lindex $argv 1]]
source [lindex $argv 0]
if {$opened ne {project -revision revision}} {error "wrong project arguments"}
''')
            result = subprocess.run(["tclsh", str(harness), str(script), str(prefix)],
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            rows = prefix.with_suffix(".registers.tsv").read_text()
            edges = prefix.with_suffix(".edges.tsv").read_text()
            self.assertIn("unresolved_clock", rows)
            self.assertIn("missing_seed", edges)
            self.assertIn("fanin_empty_query", edges)
            self.assertIn("NOT_PROOF_OF_DISCONNECTION", edges)
            self.assertIn("hq_hdrout0_i[135]", rows)
            self.assertIn("hq_hdrout1_i[135]~SynDup", rows)
            self.assertIn("pp_qc_hdr[135]", rows)
            self.assertNotIn("[134]", rows)
            again = subprocess.run(["tclsh", str(harness), str(script), str(prefix)],
                                   capture_output=True, text=True)
            self.assertNotEqual(again.returncode, 0)
            self.assertIn("refusing to overwrite evidence", again.stderr)


if __name__ == "__main__":
    unittest.main()
