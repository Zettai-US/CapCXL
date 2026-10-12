#!/usr/bin/env python3
"""Fit the full board-mode interceptor and SAT, with registered external ports.

Uses the same source-hashed fitting/reporting workflow as isolated SAT timing.
This includes response-to-admission paths, but no CXL IP, backend, CDC or pins.
"""

import characterize_capcxl_sat as timing


def main():
    timing.SOURCES = ["rtl/capcxl_pkg.sv", "rtl/capcxl_reset_sync.sv",
                      "rtl/capcxl_access_control.sv", "rtl/capcxl_sat_interceptor.sv",
                      "rtl/synth/capcxl_interceptor_timing_top.sv"]
    timing.VARIANTS = ("board_frontend",)
    timing.SCOPE = "Full board-mode interceptor and 256-entry SAT; registered shell, not board timing"
    timing.main()


if __name__ == "__main__":
    main()
