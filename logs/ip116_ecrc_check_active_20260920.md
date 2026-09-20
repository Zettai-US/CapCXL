# Active R-Tile PF0 ECRC Checker A/B (2026-09-20)

## Candidate

- Project: `ia780i_type3_ip116_ecrc_check_active`
- Revision: `ia780i_type3_ip116_ecrc_check_active_bbrev1`
- Fitter seed: 5
- Generated-tree contract: PF0 ECRC checker user parameter `1`; derived hard-IP attribute `true`
- Fitter: 0 errors
- STA: setup `0.000 ns`, hold `0.000 ns`, TNS `0`, no failing endpoints
- Unconstrained clocks, ports, and path pairs: all `0`
- RBF SHA-256: `3802e7431c7f76ce279ebf3491051bf51c8d2ff9e8030750504630b7a5d8ba02`
- Prior failed candidate SHA-256: `2a12b3f3d28b9abc38f5594d255d7f29f34d630c2e054d8f8fc73f50051f126c`
- Binary comparison: different starting at byte `401469`

## Board Gate

The candidate was temporarily streamed only after timing closure and three-way
hash verification. The link recovered with DPC enabled:

- Root Port DPC status: `1f00`
- Root Port link status: `3105`
- Endpoint ID: `8086:0ddb`

The endpoint still reported:

```text
AERCap: ECRCGenCap- ECRCGenEn- ECRCChkCap- ECRCChkEn-
```

Because `ECRCChkCap+` was the required pre-write gate, no configuration write
was issued. The known-good image was restored immediately and DPC/link recovery
again passed with `DPC=1f00`, `Link=3105`, and endpoint `8086:0ddb`.

## Conclusion

Changing the active AST SystemVerilog default plus the generated `.qgsynthc`,
`.sopcinfo`, and XML metadata is not sufficient to alter the endpoint AER ECRC
capability. The remaining control source is below those generated files, likely
in the R-Tile IP parameterization/configuration database consumed while building
the hard block. Do not use TD clearing or host ECRC-generation disablement as a
substitute for repairing that contract.
