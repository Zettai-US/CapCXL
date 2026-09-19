from pathlib import Path
import csv
import tempfile
import unittest

from decode_cfg_native import decode_header, vector, read_samples, decode_capture


class NativeHeaderTest(unittest.TestCase):
    def test_known_read_and_completion(self):
        read = decode_header(int("0400800100005a0f0100000000000000", 16))
        cpl = decode_header(int("4a0000010000000400005a0000000000", 16))
        self.assertEqual((read["kind"], read["bdf"], read["offset"]), ("CfgRd0", "01:00.0", 0))
        self.assertEqual((read["requester"], read["tag"]), (cpl["requester"], cpl["tag"]))
        self.assertEqual((cpl["kind"], cpl["status"], cpl["byte_count"]), ("CplD", 0, 4))

    def test_old_capture_is_pf1_bar_not_pf0_aer(self):
        write = decode_header(int("4400800100003c0f0101001000000000", 16))
        self.assertEqual((write["kind"], write["bdf"], write["offset"]), ("CfgWr0", "01:00.1", 0x10))
        self.assertEqual((write["first_be"], write["last_be"], write["length_dw"]), (15, 0, 1))

    def test_unknown_bits_are_not_zero_filled(self):
        self.assertEqual(vector({"dut|x[0]": "1", "dut|x[1]": "0"}, "|x", 2), 1)
        self.assertIsNone(vector({"dut|x[0]": "1"}, "|x", 2))
        self.assertIsNone(vector({"dut|x[0]": "X", "dut|x[1]": "0"}, "|x", 2))
        with self.assertRaises(ValueError):
            vector({"dut1|x[0]": "1", "dut2|x[0]": "0"}, "|x", 1)

    def test_csv_metadata_and_truncated_rows(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "capture.csv"
            path.write_text("Groups:\n\nData:\ntime unit: ns, dut|bit, \n0, X, \n1, 1, \n")
            self.assertEqual(list(read_samples(path)), [("0", {"dut|bit": "X"}), ("1", {"dut|bit": "1"})])
            path.write_text("Data:\ntime unit: ns, dut|bit, \n0, 1\n")
            with self.assertRaises(ValueError):
                list(read_samples(path))

    def test_parser_headers_are_preserved_without_guessing_encoding(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "parser.csv"
            prefix = "dut|cxl_io_rx_avst_parser_inst0|"
            names = [prefix + "rx_st_hvalid_p"] + [prefix + f"rx_st_hdr_p[{i}]" for i in range(128)]
            header = int("4400000100005a030100000400000000", 16)
            for unknown in (False, True):
                values = ["1"] + [str((header >> i) & 1) for i in range(128)]
                if unknown:
                    values[-1] = "X"
                with path.open("w", newline="") as stream:
                    writer = csv.writer(stream)
                    writer.writerow(["Data:"])
                    writer.writerow(["time unit: ns"] + names)
                    writer.writerow([0] + values)
                result = decode_capture(path)
                self.assertEqual(result["events"], [])
                event = result["parser_events"][0]
                self.assertEqual(event["stage"], "parser0/p")
                self.assertEqual(event["full_header_known"], not unknown)
                self.assertEqual(event["header_raw"], None if unknown else f"{header:032x}")
                self.assertIsNone(event["controls"]["dvalid"])


if __name__ == "__main__":
    unittest.main()
