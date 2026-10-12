#!/usr/bin/env python3
"""Cross-check the SHA/HMAC RTL and actual DOE engine against Python hashlib/hmac."""
import argparse
import hashlib
import hmac
import json
from pathlib import Path
import random
import re

from bench_capcxl_core import ROOT, execute
from check_capcxl_core_correctness import compile_top

DEVELOPMENT_KEY = bytes.fromhex('a5a53c3c6969f0f0deadbeefcafebabe11112222333344445555666677778888')


def reference_hmac(key, message):
    return hmac.new(key, message, hashlib.sha256).digest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    parser.add_argument('--simulator', choices=['verilator', 'vcs'], default='verilator')
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    # RFC4231 cases 1..4 (keys fit the core's <=32-byte interface).
    rfc = [
        (b'\x0b'*20, b'Hi There', 'b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7'),
        (b'Jefe', b'what do ya want for nothing?', '5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843'),
        (b'\xaa'*20, b'\xdd'*50, '773ea91e36800e46854db8ebd09181a72959098b3ef8c122d9635514ced565fe'),
        (bytes(range(1,26)), b'\xcd'*50, '82558a389a443c0ea4cc819899f2083a85f0faa3e578f8077a2e3ff46729665b'),
    ]
    rng = random.Random(0xC0FFEE)
    vectors = [(key, message) for key, message, _ in rfc]
    for key, message, expected in rfc:
        assert reference_hmac(key, message).hex() == expected
    # Match Random.randbytes while retaining Python 3.6 compatibility on IC_EDA.
    def randbytes(n):
        return rng.getrandbits(n*8).to_bytes(n, 'little') if n else b''
    vectors += [(randbytes(32), randbytes(n)) for n in range(65)]
    vectors += [(randbytes(32), randbytes(rng.randrange(65))) for _ in range(128)]
    vector_path = build / 'hmac-vectors.txt'
    vector_path.write_text(''.join(f'{key.ljust(32, bytes(1)).hex()} {message.ljust(64, bytes(1)).hex()} {len(message)} {reference_hmac(key, message).hex()}\n' for key, message in vectors))
    crypto_sources = ['rtl/capcxl_sha256_block.sv', 'rtl/capcxl_hmac_sha256.sv']
    sources = crypto_sources + ['rtl/tb/tb_capcxl_spdm_crypto.sv']
    binary = compile_top(args.simulator, build/'hmac', 'tb_capcxl_spdm_crypto', sources)
    code, output, _ = execute([binary, '+VECTORS='+str(vector_path)], build/'hmac', build/'hmac/run.log', 120)
    hmac_pass = code == 0 and f'SPDM_HMAC_PASS vectors={len(vectors)}' in output and 'Fatal' not in output
    sources += ['rtl/capcxl_pkg.sv', 'rtl/capcxl_spdm_engine.sv', 'rtl/tb/tb_capcxl_spdm_engine.sv']
    binary = compile_top(args.simulator, build/'engine', 'tb_capcxl_spdm_engine', ['rtl/capcxl_pkg.sv']+crypto_sources+['rtl/capcxl_spdm_engine.sv', 'rtl/tb/tb_capcxl_spdm_engine.sv'])
    code, output, _ = execute([binary], build/'engine', build/'engine/run.log', 120)
    results = re.findall(r'SPDM_ENGINE_RESULT host=([0-9a-f]+) nonce=([0-9a-f]+) key=([0-9a-f]+)', output)
    mismatches = [i for i,(host,nonce,key) in enumerate(results) if reference_hmac(DEVELOPMENT_KEY, bytes.fromhex(host+nonce)).hex()!=key]
    engine_pass = code==0 and len(results)==40 and not mismatches and 'SPDM_ENGINE_PASS' in output and 'Fatal' not in output
    # These are full 256-bit results: a zero/collapsed derivation cannot pass.
    unique_keys = len({key for _,_,key in results})
    engine_pass &= unique_keys == 40
    report = dict(passed=hmac_pass and engine_pass, simulator=args.simulator,
                  hmac_pass=hmac_pass, hmac_vectors=len(vectors), rfc4231_cases=4,
                  engine_pass=engine_pass, engine_sessions=len(results), mismatches=mismatches,
                  unique_session_keys=unique_keys,
                  source_sha256={s:hashlib.sha256((ROOT/s).read_bytes()).hexdigest() for s in sources},
                  protocol_scope='Prototype HMAC derivation only; public development key and LFSR nonce. Not authenticated DSP0274 SPDM.')
    (build/'crypto.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({k:v for k,v in report.items() if k!='source_sha256'},indent=2))
    if not engine_pass: print(output[-4000:])
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
