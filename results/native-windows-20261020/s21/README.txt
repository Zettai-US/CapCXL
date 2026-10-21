S21 physical package, flash and coldboot evidence
=================================================

The reviewed 450 MHz ABI-4 image was assembled, flashed in the reserved slot,
readback-hashed and selected on 2026-10-20. The host completed graceful poweroff
and coldboot into 6.18-rc5 + LAM. Current-boot FPGA attestation and the native
window acceptance were NOT executed before the turn was interrupted.

On 2026-10-21 the host had a later boot on 7.0.0-38-generic, native PCI identity
and unbound PFs. No DAX device or native-s21 acceptance service existed. This
is not a verified current image or a successful native window test.

The revised research target excludes the host OS from trust; ABI 4 remains a
separate trusted-kernel baseline. No further hardware mutations were made.
Physical timing/CDC: results/windows-pipeline-20261020/board-checkpoints/s21.
