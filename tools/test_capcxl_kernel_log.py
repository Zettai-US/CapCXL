import unittest
from capcxl_kernel_log import kernel_log_delta


class KernelLogAuditTest(unittest.TestCase):
    def setUp(self):
        self.before = ''.join(f'[{i:06d}.123456] event {i}\n' for i in range(64))

    def test_append_and_old_record_eviction(self):
        new = '[000065.123456] Hardware Error: preserve this\n'
        self.assertEqual(kernel_log_delta(self.before, self.before+new), new)
        rotated = ''.join(self.before.splitlines(keepends=True)[40:])+new
        self.assertEqual(kernel_log_delta(self.before, rotated), new)

    def test_missing_boundary_is_not_a_clean_log(self):
        with self.assertRaises(ValueError):
            kernel_log_delta(self.before, '[000100.123456] new records only\n')

    def test_ambiguous_and_truncated_boundary(self):
        boundary = ''.join(self.before.splitlines(keepends=True)[-16:])
        for after in (boundary+boundary, boundary[1:]):
            with self.assertRaises(ValueError):
                kernel_log_delta(self.before, after)


if __name__ == '__main__':
    unittest.main()
