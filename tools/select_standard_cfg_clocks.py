"""Record observable clock candidates; final acquisition-domain checks qualify them."""
import argparse
import csv
from pathlib import Path


def select(inventory, names, template_clocks, output):
    with inventory.open(newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    slow_domains = {row["clock_domains"] for row in rows
        if "|p0_csb2wire_inst|" in row["rtl_alias"] and float(row["periods_ns"]) == 4.0}
    if len(slow_domains) != 1:
        raise ValueError("ambiguous fitted slow domain")
    with names.open(newline="") as stream:
        candidates = {row["node"] for row in csv.DictReader(stream, delimiter="\t")
            if row["observable_type"] == "stp_pre_synthesis"
            and row["node"].endswith("m3_99_1__hssi_dcm__pld_pcs_rx_clk_out_dcm[0]")}
    if len(candidates) != 1:
        raise ValueError("missing or ambiguous observable RX DCM clock candidate")
    with template_clocks.open(newline="") as stream:
        previous = list(csv.DictReader(stream, delimiter="\t"))
    clock_rows = [{"node": row["node"], "clock_domain": row["clock_domain"],
        "period_ns": row["constraint_period_ns"], "qualification": "previous_native_domain_receipt"}
        for row in previous if row["node"] == "u_capcxl|ip2hdm_clk"]
    if len(clock_rows) != 1:
        raise ValueError("missing HIP reference clock receipt")
    clock_rows.append({"node": next(iter(candidates)), "clock_domain": next(iter(slow_domains)),
        "period_ns": "4.000", "qualification": "observable_candidate_requires_acquisition_domain_check"})
    with output.open("x", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=["node", "clock_domain", "period_ns", "qualification"], delimiter="\t")
        writer.writeheader()
        writer.writerows(clock_rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("inventory", "names", "template-clocks", "output"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    args = parser.parse_args()
    select(args.inventory, args.names, args.template_clocks, args.output)
