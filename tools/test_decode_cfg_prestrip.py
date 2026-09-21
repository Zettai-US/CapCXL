import csv
from pathlib import Path
import tempfile
import unittest

from decode_cfg_prestrip import PREFIX, SCALARS, VECTORS, decode


class PrestripDecoderTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = Path(self.tmp.name) / "tap.csv"

    def make_csv(self, omitted=None, unknown=None, native=False):
        names = [PREFIX + name for name in SCALARS]
        if native:
            names.append("dut|u_rnr_cxl_ehp_wrapper|rx_st0_hvalid")
        names += [PREFIX + f"{name}[{bit}]" for name, width in VECTORS.items()
                  for bit in range(width) if (name, bit) != omitted]
        with self.path.open("w", newline="") as stream:
            writer = csv.writer(stream)
            writer.writerow(["metadata"])
            writer.writerow(["time unit: ns", *names])
            row = {node: "0" for node in names}
            row[PREFIX + "st_sop"] = "0" if native else "1"
            if native:
                row["dut|u_rnr_cxl_ehp_wrapper|rx_st0_hvalid"] = "1"
            for bit in (0, 31, 128, 511):
                row[PREFIX + f"st_data[{bit}]"] = "1"
            if unknown is not None:
                row[PREFIX + f"st_data[{unknown}]"] = "X"
            writer.writerow(["0", *(row[node] for node in names)])

    def test_full_known_mask_and_raw_lanes(self):
        self.make_csv()
        record = decode(self.path)["rows"][0]
        self.assertEqual(record["dwords_lsb_first"][0]["raw"], "80000001")
        self.assertEqual(record["dwords_lsb_first"][4]["raw"], "00000001")
        self.assertEqual(record["dwords_lsb_first"][15]["raw"], "80000000")
        self.assertEqual(record["dwords_lsb_first"][15]["known"], "ffffffff")

    def test_unknown_bit_not_turned_into_zero(self):
        self.make_csv(unknown=128)
        record = decode(self.path)["rows"][0]
        self.assertEqual(record["dwords_lsb_first"][4]["raw"], "00000000")
        self.assertEqual(record["dwords_lsb_first"][4]["known"], "fffffffe")

    def test_missing_tap_is_rejected(self):
        self.make_csv(omitted=("st_data", 511))
        with self.assertRaisesRegex(ValueError, "incomplete st_data coverage"):
            decode(self.path)

    def test_native_request_preserves_zero_prestrip_observation(self):
        self.make_csv(native=True)
        result = decode(self.path)
        self.assertEqual(result["event_indices"], [])
        self.assertEqual(result["native_rx0_indices"], [0])
        self.assertEqual(result["rows"][0]["scalars"]["st_sop"], "0")


if __name__ == "__main__":
    unittest.main()
