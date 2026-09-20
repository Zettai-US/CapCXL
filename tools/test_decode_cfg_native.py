from pathlib import Path
import csv
import tempfile
import unittest

from decode_cfg_native import (decode_header, vector, masked_vector, masked_hex,
                               read_samples, decode_capture)


class NativeHeaderTest(unittest.TestCase):
    def test_native_payload_without_header_is_preserved(self):
        prefix = "dut|u_rnr_cxl_ehp_wrapper|rx_st0_"
        row = {prefix + "hvalid": "0", prefix + "dvalid": "1",
               prefix + "sop": "0", prefix + "eop": "1"}
        row.update(self.bits(prefix + "data", 0xdeadbeef, 256))
        row.update(self.bits(prefix + "empty", 7, 3))
        capture = self.capture([row])
        self.assertEqual(capture["events"], [])
        self.assertEqual(len(capture["rx_data_beats"]), 1)
        beat = capture["rx_data_beats"][0]
        self.assertEqual(beat["header_valid"], "0")
        self.assertEqual(beat["empty"], 7)
        self.assertEqual(int(beat["data_raw"], 16), 0xdeadbeef)

    def test_digest_and_poison_bits(self):
        base = int("44000001000078030100000400000000", 16)
        for td in (0, 1):
            for ep in (0, 1):
                header = decode_header(base | (td << 111) | (ep << 110))
                self.assertEqual((header["td"], header["ep"]), (td, ep))

    def capture(self, rows):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "capture.csv"
            names = list(rows[0])
            with path.open("w", newline="") as stream:
                writer = csv.writer(stream)
                writer.writerow(["Data:"])
                writer.writerow(["time unit: ns"] + names)
                for index, row in enumerate(rows):
                    writer.writerow([index] + [row[name] for name in names])
            return decode_capture(path)

    @staticmethod
    def bits(prefix, value, width):
        return {f"{prefix}[{i}]": str((value >> i) & 1) for i in range(width)}

    def test_split_parser_header_and_payload_cycles_are_not_dropped(self):
        prefix = "dut|cxl_io_rx_avst_parser_inst0|"
        row = {prefix + "rx_st_hvalid_p": "1", prefix + "rx_st_dvalid_p": "0"}
        row.update(self.bits(prefix + "rx_st_hdr_p", 0x44 << 120, 128))
        row.update(self.bits(prefix + "rx_st_data_p", 0x12345678, 256))
        late = dict(row)
        late.update({prefix + "rx_st_hvalid_p": "0", prefix + "rx_st_dvalid_p": "1"})
        events = self.capture([row, late])["parser_events"]
        self.assertEqual(len(events), 2)
        self.assertIsNone(events[0]["data_raw"])
        self.assertEqual(events[1]["header_valid"], "0")
        self.assertEqual(int(events[1]["data_raw"], 16), 0x12345678)
        self.assertTrue(events[1]["full_data_known"])

    def test_rx_payload_unknown_bits_are_not_zero_filled(self):
        prefix = "dut|u_rnr_cxl_ehp_wrapper|rx_st0_"
        row = {prefix + "hvalid": "1", prefix + "dvalid": "1"}
        row.update(self.bits(prefix + "hdr", int("440080010000a2030100000400000000", 16), 128))
        row.update(self.bits(prefix + "data", 0x1234, 256))
        event = self.capture([row])["events"][0]
        self.assertEqual(int(event["data_raw"], 16), 0x1234)
        self.assertEqual(event["first_be"], 3)
        row[prefix + "data[255]"] = "X"
        event = self.capture([row])["events"][0]
        self.assertIsNone(event["data_raw"])
        self.assertFalse(event["full_data_known"])

    def test_tx_payload_lane_and_ready_history(self):
        prefix = "dut|u_native_tx_observer|"
        control = (1 << 3) | (1 << 7) | (1 << 11) | (1 << 15) | (1 << 28)
        row = self.bits(prefix + "control", control, 32)
        row.update(self.bits(prefix + "hdr", int("4a0000010000000400005a0000000000", 16) << 384, 512))
        row.update(self.bits(prefix + "data", 0x0ddb8086 << 768, 1024))
        row.update(self.bits(prefix + "ready_history", 0xfffffffd, 32))
        event = self.capture([row])["events"][0]
        self.assertEqual(event["segment"], 3)
        self.assertEqual(int(event["data_raw"], 16), 0x0ddb8086)
        self.assertEqual(event["ready_history"], "fffffffd")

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

    def test_masked_vector_preserves_absent_and_x_bits(self):
        values = {"dut|x[0]": "1", "dut|x[1]": "X", "dut|x[3]": "1"}
        value, known, observed = masked_vector(values, "|x", 4)
        self.assertEqual((value, known, observed), (9, 9, [0, 1, 3]))
        self.assertEqual(masked_hex(value, known, 4), "x")

    def test_pre_unpack_boundary_keeps_missing_bits_unknown(self):
        prefix = "dut|u_rnr_cxl_ehp_wrapper|o_rx_st_"
        row = {prefix + "valid[0]": "1"}
        row.update({f"{prefix}data[{bit}]": str((0x1234 >> bit) & 1)
                    for bit in range(1024) if bit != 96})
        for name, width, missing in (("sop", 2, set()), ("eop", 2, set()),
                                     ("sop_position", 4, set()),
                                     ("eop_position", 9, {5}),
                                     ("eop_DWposition", 6, set())):
            row.update({f"{prefix}{name}[{bit}]": "0"
                        for bit in range(width) if bit not in missing})
        event = self.capture([row])["ehp_boundary_events"][0]
        self.assertFalse(event["full_data_known"])
        self.assertEqual(event["data_observed_count"], 1023)
        self.assertEqual(event["data_unknown_bits"], [96])
        self.assertEqual(event["data_masked_hex"][-4:], "1234")
        self.assertEqual(event["data_masked_hex"][-25], "x")
        self.assertFalse(event["sideband"]["eop_position"]["fully_known"])
        self.assertEqual(event["sideband"]["eop_position"]["known_mask"], 0x1df)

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
