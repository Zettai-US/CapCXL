#!/usr/bin/env python3
"""Explicit image/geometry pins for controlled native-memory acceptance.

New profiles are produced only after reviewing the candidate's fit, CDC and
functional evidence. The default remains the accepted October 12 4 GiB image.
Selecting a profile never changes decoder registers or bypasses host checks.
"""
import hashlib
import json
from pathlib import Path
import re

DEFAULT = dict(schema=1, image='capcxl_spd_20261012_s10_agib023_450mhz.rbf',
    rbf_sha256='6937307aee136e79e661d66cfd97dca464b48799ea68de79c259d295b75be668',
    hpa=0x4080000000, capacity_bytes=2**32, card_serial='9100125',
    controlled_lab_review=True)


def load_profile(path=None):
    value = json.loads(Path(path).read_text()) if path else dict(DEFAULT)
    required = set(DEFAULT)
    if not required <= value.keys():
        raise ValueError('Incomplete image profile')
    if value['schema'] != 1 or value['controlled_lab_review'] is not True:
        raise ValueError('Reviewed laboratory profile required')
    if value['card_serial'] != '9100125':
        raise ValueError('Unexpected physical card')
    if not re.fullmatch(r'[A-Za-z0-9_.-]+\.rbf',value['image']):
        raise ValueError('Invalid image name')
    if not re.fullmatch(r'[0-9a-f]{64}',value['rbf_sha256']):
        raise ValueError('Invalid image hash')
    size, hpa = value['capacity_bytes'], value['hpa']
    if type(size) is not int or size not in (2**32,2**33,2**34,2**35):
        raise ValueError('Unqualified capacity; expected 4, 8, 16 or 32 GiB')
    if type(hpa) is not int or hpa <= 0 or hpa % 2**28 or hpa+size > 2**52:
        raise ValueError('Invalid host decoder extent')
    if value.get('abi', 2) not in (2, 3):
        raise ValueError('Unsupported native memory ABI')
    if value.get('abi', 2) == 3:
        if size != 2**35 or value.get('payload_bytes') != 33317453824:
            raise ValueError('ABI 3 requires the reviewed raw/payload directory geometry')
    elif value.get('payload_bytes', size) != size:
        raise ValueError('ABI 2 has no reserved object-directory tail')
    # Bind the same selection into activation and subsequent acceptance.
    value['profile_sha256'] = hashlib.sha256(json.dumps(
        {k:v for k,v in value.items() if k != 'profile_sha256'},
        sort_keys=True,separators=(',',':')).encode()).hexdigest()
    return value
