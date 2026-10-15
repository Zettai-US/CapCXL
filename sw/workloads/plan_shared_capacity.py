#!/usr/bin/env python3
"""Capacity accounting for shared hot records and compact cold records.

This is an allocation model, not physical DDR discovery or measured capacity.
All explicitly mapped bytes, alignment and per-participant scratch are counted.
The existing hardware acceptance remains authoritative for the DAX limit.
"""
import argparse
import json

PAGE = 4096
MAX_OBJECTS = 67108864


def layout(objects, payload=1024, percent=7, processes=4, compact=True, alignment=2**21):
    if not (256 <= objects <= MAX_OBJECTS and 1024 <= payload <= 65536
            and payload % 64 == 0 and 0 <= percent <= 50 and 1 <= processes <= 8
            and alignment >= PAGE and alignment & (alignment-1) == 0):
        raise ValueError('Unsupported layout')
    record = payload + 64
    logical = objects * payload
    budget = logical * percent // 100
    control = PAGE + (processes + 1) * 65536
    hot_bytes = max(0, (budget-control)//PAGE)*PAGE
    hot_slots = hot_bytes // record
    if not hot_slots:
        hot_bytes = 0
    canonical_objects = objects - (hot_slots if compact else 0)
    canonical = ((canonical_objects*record+alignment-1)//alignment)*alignment
    used = control + hot_bytes
    return dict(objects=objects, payload_bytes_per_object=payload,
        record_bytes=record, logical_payload_bytes=logical,
        record_metadata_bytes=objects*64, dram_budget_bytes=budget,
        aggregate_dram_bytes=used, shared_hot_objects=hot_slots,
        shared_hot_mapped_bytes=hot_bytes, control_scratch_budget_bytes=control,
        canonical_objects=canonical_objects, canonical_mapped_bytes=canonical,
        canonical_layout='compact' if compact else 'reserved', canonical_alignment=alignment,
        total_reserved_bytes=canonical+used,
        capacity_overhead_bytes=canonical+used-logical,
        capacity_overhead_fraction=(canonical+used-logical)/logical,
        dram_budget_satisfied=percent == 0 or used <= budget)


def maximum(cxl_bytes, payload=1024, percent=7, processes=4, compact=True):
    if cxl_bytes < 2**21 or cxl_bytes % 2**21:
        raise ValueError('CXL capacity must be a positive multiple of 2 MiB')
    lo, hi = 255, MAX_OBJECTS+1
    while lo+1 < hi:
        mid = (lo+hi)//2
        if layout(mid,payload,percent,processes,compact)['canonical_mapped_bytes'] <= cxl_bytes:
            lo = mid
        else:
            hi = mid
    if lo < 256:
        raise ValueError('Insufficient CXL capacity')
    result = layout(lo,payload,percent,processes,compact)
    if not result['dram_budget_satisfied']:
        raise ValueError('DRAM budget cannot fit control/scratch')
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--cxl-bytes',type=int,default=2**32)
    p.add_argument('--payload-bytes',type=int,default=1024)
    p.add_argument('--dram-percent',type=int,default=7)
    p.add_argument('--processes',type=int,default=4)
    p.add_argument('--layout',choices=['compact','reserved'],default='compact')
    a = p.parse_args()
    print(json.dumps(dict(measured=False, **maximum(a.cxl_bytes,a.payload_bytes,
        a.dram_percent,a.processes,a.layout == 'compact')),indent=2))


if __name__ == '__main__':
    main()
