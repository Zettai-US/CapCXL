#!/usr/bin/env python3
"""Exercise early DAX probing and failed activation without touching hardware."""
from pathlib import Path
import tempfile
import unittest

from activate_capcxl_kernel7 import deferred_dax_probe


class ProbeOrderingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.dax = Path(self.temp.name)
        self.probe = self.dax/'drivers_autoprobe'
        self.probe.write_text('1\n')
        self.events = []

    def save(self, name, data):
        self.events.append((name, data))

    def autoload(self, authorized):
        if self.probe.read_text().strip() == '1' and not authorized:
            raise RuntimeError('kmem accesses disarmed memory')

    def test_autoload_during_registration_and_grant_is_fenced(self):
        # Counterfactual: the same asynchronous consumer is unsafe unfenced.
        with self.assertRaisesRegex(RuntimeError, 'disarmed'):
            self.autoload(False)
        with deferred_dax_probe(self.dax, self.save):
            self.autoload(False)  # region registration triggers udev
            self.autoload(False)  # SAT writes are still in progress
            self.autoload(True)   # explicit device_dax binding after grant
        self.autoload(True)
        self.assertEqual(self.probe.read_text().strip(), '1')

    def test_failed_grant_keeps_autoload_fenced(self):
        with self.assertRaisesRegex(RuntimeError, 'grant failed'):
            with deferred_dax_probe(self.dax, self.save):
                raise RuntimeError('grant failed')
        self.autoload(False)
        self.assertEqual(self.probe.read_text().strip(), '0')
        self.assertEqual(self.events[-1][0], 'dax-probe-held-after-failure.json')
        self.assertNotIn('restore-dax-probe.json', [name for name, _ in self.events])

    def test_interrupt_also_leaves_fence(self):
        with self.assertRaises(KeyboardInterrupt):
            with deferred_dax_probe(self.dax, self.save):
                raise KeyboardInterrupt()
        self.assertEqual(self.probe.read_text().strip(), '0')

    def test_preexisting_disabled_setting_is_preserved(self):
        self.probe.write_text('0\n')
        with deferred_dax_probe(self.dax, self.save):
            self.autoload(False)
        self.assertEqual(self.probe.read_text().strip(), '0')


if __name__ == '__main__':
    unittest.main()
