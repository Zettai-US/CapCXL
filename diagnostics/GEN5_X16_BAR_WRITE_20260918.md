# Gen5 x16 BAR write test preflight

## Result

The requested hardware BAR write test is blocked before MMIO access. No BAR
write, config write, bus rescan, reboot, image load or flash operation was
performed in this test. No hardware write correctness or bandwidth is claimed.

On lanxin2, root port `0003:00:00.0` reports link status `3105` (Gen5 x16),
DPC status `1f00`, control `003a`, and zero AER status at `104/110/130`.
Both `0003:01:00.0` and `0003:01:00.1` have all-zero sysfs resource tables,
no `resource0` or other numbered BAR mapping files, enable count zero, and no
bound driver. One PF0 BAR0 configuration read at `10.L` returned `00000000`;
the subsequent root error and link checks remained healthy. A zero BAR value
alone does not establish that a BAR is unimplemented: no destructive BAR-size
probe was performed.

The boot ID remains `40bc0d8d-8dca-4027-93c6-90bfb2d72fdb`.
Raw final checks and filtered kernel messages are saved in
`logs/capcxl-bar-preflight-20260918.txt` and
`logs/capcxl-bar-preflight-20260918-kernel.txt`.

## Source and simulation checks

The complete giga checkout passed all six cases in
`tools/test_capcxl_bar_path.py`, including Verilator execution of the
256-to-64-bit Avalon adapter. These are source/simulation checks, not board
traffic measurements or proof that the active image exposes a usable BAR.

The IP source and generated wrapper select `PF1_BAR01_SIZE=2` MB. The private
PIO backend routes completions to PF0. This deserves a fitted/configuration
mapping audit; the parameter name alone does not establish which current host
function implements the aperture or why enumeration recorded no resources.

The memory-only router disables private CEU/SAT routing. Its identity fields
are read-only; the writable HDM fields are functional decoder controls, not
scratch registers. The existing `sw/bar_test.c` enables functions, writes
COMMAND and provisions CEU keys, so it was not executed as a generic BAR test.

## Required next steps

First verify the active image's BAR configuration read path, sizing response,
function selection and host bridge resource window. Configure/assign a BAR
only after a bounded recovery and capture plan is established, because this
device has a known configuration-write timeout history. Do not use `/dev/mem`
with a guessed address to bypass missing BAR resources.

Then expose a dedicated read/write scratch register or scratch RAM with no
decoder/key side effects and positively qualify its BAR read route. A hardware
write test must include device-side acceptance and same-device readback after
the posted write, plus AER/DPC checks and restoration of scratch state. A
successful CPU store alone would not prove device receipt or a PCIe completion
for the posted write. Only then run sustained size/burst sweeps for measured
write bandwidth; link negotiation alone is not throughput evidence.
