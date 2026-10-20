"""Reject incomplete or falsely green board timing evidence."""
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import summarize_capcxl_board_timing as report


class BoardTimingEvidenceTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.build = Path(self.tmp.name)
        self.audit = self.build / 'timing_audit'
        self.audit.mkdir()
        (self.build / 'board-build.json').write_text('{"status":"FITTED","seed":5}')
        (self.build / 'ia780i_golden_top_bbrev1.qsf').write_text('set_global_assignment -name SEED 5\n')
        (self.build / 'rtl').mkdir()
        (self.build / 'rtl/capcxl_g5x8x2_top.sv').write_text(
            "mc_top u_mc_top (.emif_avmm_1_axi_0(1'b1));\n"
            'capcxl_reset_sync #(.EXTRA_RELEASE_CYCLES(16)) u_capcxl_reset_sync ();')
        (self.build / 'output_files').mkdir()
        (self.build / 'output_files/ia780i_golden_top_bbrev1.fit.rpt').write_text(
            '; Fitter Initial Placement Seed ; 5 ; 1 ;\n')
        (self.build / 'output_files/ia780i_golden_top_bbrev1.syn.rpt').write_text(
            '; fifo ; 100 ; 600 ; 43200 ; 0 ; 0 ; 6.0 ; '
            'u_capcxl|u_mc_top|GENFOR_CHAN_COUNT[1].inst_cdc_reqfifo ; '
            'mc_single_chan_cdc_reqfifo_ver2 ; altera_work ;\n'
            '; fifo ; 100 ; 600 ; 133376 ; 0 ; 0 ; 6.0 ; '
            'u_capcxl|u_mc_top|GENFOR_CHAN_COUNT[1].inst_rspfifo_rchan ; '
            'rspfifo_580b_256w ; altera_work ;\n')
        (self.build / 'output_files/ia780i_golden_top_bbrev1.fit.retime.rpt').write_text(
            '; Reset Sequence Requirement ;\n'
            '; Clock Name ; Number of additional cycles ;\n'
            '; u_cxl.coreclkout_hip ; 6 ;\n; other_clock ; 0 ;\n'
            'Note: Due to retiming optimizations\n')
        (self.audit / 'corners.tsv').write_text('corner\thold_only\nslow\t0\n')
        (self.audit / 'device_model.tsv').write_text('device\tfinal_timing_model\nAGIB023R18A1E2VR0\t1\n')
        timing = 'corner\tcheck\tslack_ns\tfrom\tto\thas_violation\n'
        counts = 'corner\tcheck\tstart_end_pairs\tendpoints\n'
        for kind in ('setup', 'hold', 'recovery', 'removal'):
            timing += f'slow\t{kind}\t0.2\tinput_q\toutput_q\t0\n'
            counts += f'slow\t{kind}\t0\t0\n'
        (self.audit / 'timing.tsv').write_text(timing)
        (self.audit / 'violation_counts.tsv').write_text(counts)
        for name in ('violating_pairs', 'reset_exception_paths', 'reset_exception_timing'):
            (self.audit / (name+'.tsv')).write_text('corner\tcheck\tslack_ns\tfrom\tto\n')
        checks = ''.join(f'CapCXL Checks||Summary\t{k}\t0\n'
                         for k in ('no_clock', 'multiple_clock', 'loops', 'uncertainty'))
        checks += ''.join(f'CapCXL Unconstrained||Summary\t{k}\t0\t0\n' for k in (
            'Illegal Clocks', 'Unconstrained Clocks', 'Unconstrained Input Ports',
            'Paths from Unconstrained Input Ports (Pairs-Only)', 'Unconstrained Output Ports',
            'Paths to Unconstrained Output Ports (Pairs-Only)'))
        checks += 'CapCXL Pulse slow\tSlack\tClock\nCapCXL Pulse slow\t0.1\tcore\n'
        (self.audit / 'checks.tsv').write_text(checks)
        (self.audit / 'signoff.tsv').write_text(''.join(f'Design Closure Summary\t{k}\tPass\n' for k in (
            'Design Closure Summary', 'Design Assistant Summary',
            'Timing Closure', 'Setup Summary', 'Hold Summary', 'Recovery Summary', 'Removal Summary',
            'Minimum Pulse Width Summary', 'Max Skew Summary', 'Net Delay Summary', 'Metastability Summary')))
        (self.audit / 'retained_entries.tsv').write_text('index\tregister_copies\n'+
                                                       ''.join(f'{i}\t1\n' for i in range(256)))
        (self.audit / 'resources.tsv').write_text(''.join(f'Fitter||Fitter Summary\t{k}\t1\n' for k in (
            'Logic utilization (in ALMs)', 'Total dedicated logic registers', 'Total block memory bits',
            'Total RAM Blocks', 'Total DSP Blocks')))

    def run_report(self):
        with patch('sys.argv', ['report', '--build-dir', str(self.build)]), contextlib.redirect_stdout(io.StringIO()):
            report.main()
        return json.loads((self.audit / 'summary.json').read_text())

    def test_complete_nonnegative_evidence_passes(self):
        self.assertTrue(self.run_report()['passed'])

    def test_reported_seed_comes_from_fitter(self):
        (self.build/'board-build.json').write_text('{"status":"FITTED","seed":20}')
        result = self.run_report()
        self.assertEqual(result['seed'], 5)
        self.assertEqual(result['requested_seed'], 20)
        self.assertFalse(result['seed_matches_requested'])

    def test_changed_or_missing_seed_is_rejected(self):
        path = self.build/'ia780i_golden_top_bbrev1.qsf'
        for text in ['set_global_assignment -name SEED 20\n', '',
                     'set_global_assignment -name SEED 5\n'*2]:
            with self.subTest(text=text):
                path.write_text(text)
                with self.assertRaisesRegex(ValueError, 'fitted seed'):
                    self.run_report()

    def test_audit_stage_requires_completed_build_stages(self):
        manifest = {'status': 'TIMING-SUMMARY', 'seed': 5,
                    'stages': {stage: {'exit_code': 0} for stage in ('syn', 'fit', 'sta')}}
        path = self.build / 'board-build.json'
        path.write_text(json.dumps(manifest))
        self.assertTrue(self.run_report()['passed'])
        for stage in ('syn', 'fit', 'sta'):
            with self.subTest(stage=stage):
                manifest['stages'][stage]['exit_code'] = 1
                path.write_text(json.dumps(manifest))
                with self.assertRaisesRegex(ValueError, 'Fit is not complete'):
                    self.run_report()
                manifest['stages'][stage]['exit_code'] = 0

    def test_design_assistant_failure_prevents_full_signoff(self):
        p = self.audit / 'signoff.tsv'
        p.write_text(p.read_text().replace('Design Closure Summary\tDesign Closure Summary\tPass',
                                          'Design Closure Summary\tDesign Closure Summary\tFail').replace(
                     'Design Assistant Summary\tPass', 'Design Assistant Summary\tHigh Severity Violations'))
        result = self.run_report()
        self.assertTrue(result['timing_passed'])
        self.assertFalse(result['native_design_closure_passed'])
        self.assertFalse(result['passed'])

    def test_nonfinal_device_model_prevents_signoff(self):
        (self.audit / 'device_model.tsv').write_text('device\tfinal_timing_model\nAGIB023R18A1E2VR0\t0\n')
        result = self.run_report()
        self.assertTrue(result['timing_passed'])
        self.assertFalse(result['device_model']['passed'])
        self.assertFalse(result['passed'])

    def test_disconnected_backend_prevents_signoff(self):
        path = self.build / 'rtl/capcxl_g5x8x2_top.sv'
        path.write_text(path.read_text().replace("1'b1", "1'b0"))
        result = self.run_report()
        self.assertFalse(result['backend_retention']['passed'])
        self.assertFalse(result['passed'])

    def test_pruned_payload_prevents_signoff(self):
        path = self.build / 'output_files/ia780i_golden_top_bbrev1.syn.rpt'
        path.write_text(path.read_text().replace('43200', '192'))
        result = self.run_report()
        self.assertFalse(result['backend_retention']['passed'])
        self.assertFalse(result['passed'])

    def test_missing_actual_memory_evidence_is_rejected(self):
        (self.build / 'output_files/ia780i_golden_top_bbrev1.syn.rpt').write_text('')
        with self.assertRaisesRegex(ValueError, 'resource row'):
            self.run_report()

    def test_pruned_read_response_prevents_signoff(self):
        path = self.build / 'output_files/ia780i_golden_top_bbrev1.syn.rpt'
        path.write_text(path.read_text().replace('133376', '256'))
        result = self.run_report()
        self.assertFalse(result['backend_retention']['passed'])
        self.assertFalse(result['passed'])

    def test_missing_device_model_evidence_is_rejected(self):
        (self.audit / 'device_model.tsv').unlink()
        with self.assertRaises(FileNotFoundError):
            self.run_report()

    def test_malformed_device_model_evidence_is_rejected(self):
        (self.audit / 'device_model.tsv').write_text('device\tfinal_timing_model\nAGIB023R18A1E2VR0\tunknown\n')
        with self.assertRaisesRegex(ValueError, 'timing model'):
            self.run_report()

    def test_missing_corner_check_is_rejected(self):
        p = self.audit / 'violation_counts.tsv'
        p.write_text(p.read_text().replace('slow\thold\t0\t0\n', ''))
        with self.assertRaisesRegex(ValueError, 'coverage'):
            self.run_report()

    def test_unreported_failure_is_rejected(self):
        with (self.audit / 'violating_pairs.tsv').open('a') as f:
            f.write('slow\tsetup\t-0.1\tinput_q\toutput_q\n')
        with self.assertRaisesRegex(ValueError, 'count mismatch'):
            self.run_report()

    def test_entire_missing_corner_is_rejected(self):
        with (self.audit / 'corners.tsv').open('a') as f:
            f.write('fast\t0\n')
        with self.assertRaisesRegex(ValueError, 'coverage'):
            self.run_report()

    def test_excluded_reset_failure_prevents_signoff(self):
        with (self.audit / 'reset_exception_paths.tsv').open('a') as f:
            f.write('slow\trecovery\t-0.1\treset_q\tstate_q\n')
        r = self.run_report()
        self.assertTrue(r['timing_passed'])
        self.assertFalse(r['passed'])

    def test_unconstrained_path_prevents_signoff(self):
        p = self.audit / 'checks.tsv'
        p.write_text(p.read_text().replace('Unconstrained Input Ports\t0\t0', 'Unconstrained Input Ports\t1\t1'))
        self.assertFalse(self.run_report()['passed'])

    def test_mailbox_reset_synchronizer_exception_is_reported(self):
        with (self.audit / 'reset_exception_paths.tsv').open('a') as f:
            f.write('slow\trecovery\t-0.1\treset_q\tu_capcxl|u_spdm_key_cdc|u_src_reset_sync|sync_ff[0]\n')
        result = self.run_report()
        self.assertEqual(result['intentional_mailbox_reset_exception_pairs'], 1)
        self.assertEqual(result['unexpected_reset_exception_pairs'], 0)

    def test_mailbox_functional_reset_cannot_be_waived(self):
        with (self.audit / 'reset_exception_paths.tsv').open('a') as f:
            f.write('slow\trecovery\t-0.1\treset_q\tu_capcxl|u_spdm_key_cdc|request_q\n')
        result = self.run_report()
        self.assertFalse(result['passed'])
        self.assertEqual(result['unexpected_reset_exception_pairs'], 1)

    def test_csr_reset_synchronizer_exceptions_are_narrow(self):
        p = self.audit / 'reset_exception_paths.tsv'
        instances = ('u_cafu_cdc|u_src_reset_sync',
                     'u_cafu_cdc|u_dst_reset_sync',
                     'u_csr_fabric|u_cfg_reset_sync',
                     'u_cafu_guard|u_reset_sync')
        with p.open('a') as f:
            for instance in instances:
                for register in ('sync_ff[0]', 'release_q[0]'):
                    f.write(f'slow\trecovery\t-0.1\treset_q\tu_capcxl|{instance}|{register}\n')
        result = self.run_report()
        self.assertTrue(result['passed'])
        self.assertEqual(result['intentional_mailbox_reset_exception_pairs'], 8)
        with p.open('a') as f:
            for endpoint in ('u_cafu_cdc|request_hold_q[0]',
                             'u_cafu_cdc|u_src_reset_sync|other_q[0]',
                             'u_cafu_guard|pending_read_q',
                             'u_csr_fabric|hdm_cfg_q[2]'):
                f.write(f'slow\trecovery\t-0.1\treset_q\tu_capcxl|{endpoint}\n')
        result = self.run_report()
        self.assertFalse(result['passed'])
        self.assertEqual(result['unexpected_reset_exception_pairs'], 4)

    def test_explicit_async_fifo_endpoint_exception_is_reported(self):
        with (self.audit / 'reset_exception_paths.tsv').open('a') as f:
            f.write('slow\trecovery\t-0.1\treset_q\tu_mc_top|inst_cdc_reqfifo|reqfifo_inst|dcfifo_component|reset_q\n')
        r = self.run_report()
        self.assertTrue(r['passed'])
        self.assertEqual(r['intentional_fifo_reset_exception_pairs'], 1)
        self.assertEqual(r['unexpected_reset_exception_pairs'], 0)

    def test_response_fifo_reset_sync_exceptions_are_narrow(self):
        p = self.audit / 'reset_exception_paths.tsv'
        with p.open('a') as f:
            for channel in ('b', 'r'):
                f.write('slow\trecovery\t-1.0\treset_q\tu_mc_top|inst_rspfifo_' +
                        channel + 'chan|fifo_0|dcfifo_component|auto_generated|wraclr|dffe3a[0]\n')
        report = self.run_report()
        self.assertTrue(report['passed'])
        self.assertEqual(report['intentional_fifo_reset_exception_pairs'], 2)
        with p.open('a') as f:
            f.write('slow\trecovery\t-1.0\treset_q\tu_mc_top|inst_rspfifo_rchan|fifo_0|dcfifo_component|auto_generated|wrptr[0]\n')
        report = self.run_report()
        self.assertFalse(report['passed'])
        self.assertEqual(report['unexpected_reset_exception_pairs'], 1)

    def test_missing_sat_entry_is_rejected(self):
        p = self.audit / 'retained_entries.tsv'
        p.write_text(p.read_text().replace('127\t1\n', ''))
        with self.assertRaises(ValueError): self.run_report()

    def test_board_retains_all_entries_exposed_by_its_bar(self):
        p = self.audit / 'retained_entries.tsv'
        p.write_text('index\tregister_copies\n'+''.join(f'{i}\t1\n' for i in range(128)))
        self.assertTrue(self.run_report()['passed'])

    def test_native_profile_requires_all_256_entries(self):
        p = self.audit / 'retained_entries.tsv'
        self.assertEqual(report.board_entries(p, 256)['required_programmable_entries'], 256)
        p.write_text(p.read_text().replace('255\t1\n', ''))
        with self.assertRaises(ValueError): report.board_entries(p, 256)

    def test_native_profile_requires_second_slice_evidence(self):
        (self.build / 'board-build.json').write_text(
            '{"status":"FITTED","seed":5,"native_memory_profile":true}')
        with self.assertRaises(FileNotFoundError): self.run_report()

    def test_standard_timing_failure_prevents_signoff(self):
        p = self.audit / 'signoff.tsv'
        p.write_text(p.read_text().replace('Timing Closure\tPass', 'Timing Closure\tFail')
                     .replace('Net Delay Summary\tPass', 'Net Delay Summary\tFail'))
        self.assertFalse(self.run_report()['passed'])

    def test_missing_standard_signoff_is_rejected(self):
        (self.audit / 'signoff.tsv').write_text('')
        with self.assertRaisesRegex(ValueError, 'signoff coverage'): self.run_report()

    def test_insufficient_reset_extension_prevents_signoff(self):
        (self.build / 'rtl/capcxl_g5x8x2_top.sv').write_text(
            'capcxl_reset_sync #(.EXTRA_RELEASE_CYCLES(5)) u_capcxl_reset_sync ();')
        result = self.run_report()
        self.assertTrue(result['timing_passed'])
        self.assertFalse(result['reset_sequence']['passed'])
        self.assertFalse(result['passed'])

    def test_missing_reset_sequence_report_is_rejected(self):
        (self.build / 'output_files/ia780i_golden_top_bbrev1.fit.retime.rpt').unlink()
        with self.assertRaisesRegex(ValueError, 'reset sequence'): self.run_report()

    def test_other_clock_reset_requirement_needs_its_own_allowance(self):
        path = self.build / 'output_files/ia780i_golden_top_bbrev1.fit.retime.rpt'
        path.write_text(path.read_text().replace('; other_clock ; 0 ;', '; other_clock ; 1 ;'))
        self.assertFalse(self.run_report()['passed'])


if __name__ == '__main__':
    unittest.main()
