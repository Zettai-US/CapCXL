from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).with_name("check_cfg_parser_clocks.tcl")
ALIAS = "dut|cxl_io_cfg_inst|cxl_io_rx_avst_parser_multiseg_top|cxl_io_rx_avst_parser_inst0|rx_st_hdr_d[0]"
HARNESS = r'''
proc load_package args {}
proc project_open args {}
proc create_timing_netlist args {}
proc read_sdc args {}
proc update_timing_netlist args {}
proc delete_timing_netlist args {}
proc project_close args {}
proc foreach_in_collection {var collection body} {
    uplevel 1 [list foreach $var $collection $body]
}
set mode [lindex $argv 3]
set alias {dut|cxl_io_cfg_inst|cxl_io_rx_avst_parser_multiseg_top|cxl_io_rx_avst_parser_inst0|rx_st_hdr_d[0]}
set regs [list $alias "${alias}~SynDup"]
if {$mode eq "missing"} {set regs {}}
set queries 0
proc get_registers args {
    incr ::queries
    if {$::queries != 1} {error "repeated full-design register query"}
    if {[lindex $args end] ne {*|cxl_io_cfg_inst|*}} {error "receive/error scopes omitted"}
    return $::regs
}
proc get_register_info args {return [lindex $args end]}
proc get_collection_size value {return [llength $value]}
proc get_clocks args {
    set reg [lindex $args end]
    if {$::mode eq "ambiguous"} {return {hip other}}
    if {$::mode eq "bad_copy" && [string match *~SynDup $reg]} {return slow}
    return hip
}
proc get_clock_info {option clock} {
    if {$option eq "-name"} {return $clock}
    if {$::mode eq "bad_period"} {return 4.0}
    return 2.222
}
set quartus(args) [list project revision [lindex $argv 1] [lindex $argv 2]]
source [lindex $argv 0]
'''


@unittest.skipUnless(shutil.which("tclsh"), "Tcl runtime unavailable")
class ParserClockGateTest(unittest.TestCase):
    def run_gate(self, mode, extra="", alias=ALIAS):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            harness, candidates, output = [root / x for x in ("harness.tcl", "candidates.tsv", "result.tsv")]
            harness.write_text(HARNESS.replace(ALIAS, alias))
            candidates.write_text(f"rtl_alias\tclock_domain\tperiod_ns\n{alias}\thip\t2.222\n" + extra)
            result = subprocess.run(["tclsh", str(harness), str(SCRIPT), str(candidates), str(output), mode],
                                    capture_output=True, text=True)
            return result, output.read_text() if output.exists() else ""

    def test_every_physical_copy_is_checked_with_one_inventory(self):
        result, output = self.run_gate("ok")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(len(output.splitlines()), 3)
        self.assertIn("~SynDup", output)

    def test_missing_register_is_rejected(self):
        result, _ = self.run_gate("missing")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("missing fitted parser candidate", result.stderr)

    def test_receive_fifo_alias_is_qualified(self):
        alias = "dut|cxl_io_cfg_inst|rx_hdr_data_fifos_inst|pld_if_i_ff.rx_st_hdr_s0_o[0]"
        result, output = self.run_gate("ok", alias=alias)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(alias, output)

    def test_wrong_clock_on_only_duplicate_is_rejected(self):
        result, _ = self.run_gate("bad_copy")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("parser clock mismatch", result.stderr)

    def test_ambiguous_clock_is_rejected(self):
        result, _ = self.run_gate("ambiguous")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("ambiguous clock", result.stderr)

    def test_wrong_period_is_rejected(self):
        result, _ = self.run_gate("bad_period")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("parser clock mismatch", result.stderr)

    def test_reports_all_missing_aliases_without_short_circuit(self):
        result, _ = self.run_gate("missing", f"{ALIAS}other\thip\t2.222\n")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("REJECT: missing fitted parser candidate: " + ALIAS, result.stderr)
        self.assertIn("REJECT: missing fitted parser candidate: " + ALIAS + "other", result.stderr)
        self.assertIn("rejected 2 checks across 2 aliases", result.stderr)


if __name__ == "__main__":
    unittest.main()
