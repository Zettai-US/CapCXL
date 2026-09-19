import shutil
import subprocess
from pathlib import Path
import tempfile
import unittest
import xml.etree.ElementTree as ET

from review_stp_roundtrip import signature


BASE = '<session><instance name="x"><signal_set><clock name="hip"/><trigger><wire name="hvalid"/></trigger></signal_set></instance></session>'


class StpRoundtripTest(unittest.TestCase):
    def test_gui_only_roundtrip(self):
        before, after = ET.fromstring(BASE), ET.fromstring(BASE)
        after.find('.//signal_set').set('is_expanded', 'true')
        after.find('.//trigger').set('is_expanded', 'true')
        ET.SubElement(after.find('instance'), 'position_info')
        ET.SubElement(after, 'global_info')
        ET.indent(after)
        self.assertEqual(signature(before), signature(after))

    def test_functional_differences_rejected(self):
        for path, attr, value in [('.//clock', 'name', 'jtag'),
                                  ('.//wire', 'name', 'dvalid'),
                                  ('.//trigger', 'level', '0'),
                                  ('.//signal_set', 'sample_depth', '1')]:
            after = ET.fromstring(BASE)
            after.find(path).set(attr, value)
            self.assertNotEqual(signature(ET.fromstring(BASE)), signature(after))

    def test_nonempty_metadata_not_ignored(self):
        after = ET.fromstring(BASE)
        ET.SubElement(after, 'global_info', {'unexpected': 'value'})
        self.assertNotEqual(signature(ET.fromstring(BASE)), signature(after))

    def test_node_order_preserved(self):
        before = ET.fromstring('<signal_vec><wire name="a"/><wire name="b"/></signal_vec>')
        after = ET.fromstring('<signal_vec><wire name="b"/><wire name="a"/></signal_vec>')
        self.assertNotEqual(signature(before), signature(after))

    @unittest.skipUnless(shutil.which('tclsh'), 'tclsh unavailable')
    def test_validator_does_not_modify_source_and_cleans_up(self):
        script = Path(__file__).with_name('validate_cfg_stp.tcl').resolve()
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / 'source.stp'
            source.write_text(BASE)
            program = '''proc load_package {args} {}
proc open_session {args} {set ::opened [lindex $args 1]}
proc close_session {} {set f [open $::opened a]; puts $f "GUI metadata"; close $f}
set quartus(args) [list {%s}]
source {%s}
if {[file exists $::opened]} {error "scratch STP leaked"}
''' % (source, script)
            result = subprocess.run(['tclsh'], input=program, text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, '')
            self.assertIn('PASS: STP session parsed', result.stdout)
            self.assertEqual(source.read_text(), BASE)


if __name__ == '__main__':
    unittest.main()
