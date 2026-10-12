#!/usr/bin/env python3
"""Prove that the actual SPDM producer holds its published key until reset."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--build-dir', type=Path, required=True)
    args = parser.parse_args()
    build = args.build_dir.resolve()
    build.mkdir(parents=True, exist_ok=True)
    source = ROOT / 'rtl/capcxl_spdm_engine.sv'
    # The producer's held-key property must hold for EVERY KDF result and
    # completion schedule. Abstract the independently tested SHA/HMAC datapath
    # with unconstrained outputs, instead of unrolling hundreds of hash rounds.
    model = build / 'abstract_hmac.sv'
    model.write_text('''module capcxl_hmac_sha256 (
      input clk, rst_n, start, input [255:0] key,
      input [511:0] message, input [6:0] message_bytes,
      output busy, done, error, output [255:0] digest);
      (* anyseq *) reg arbitrary_busy, arbitrary_done, arbitrary_error;
      (* anyseq *) reg [255:0] arbitrary_digest;
      assign busy=arbitrary_busy, done=arbitrary_done, error=arbitrary_error;
      assign digest=arbitrary_digest;
    endmodule
''')
    assertions = '''
  logic formal_initialized = 0;
  always @(posedge clk) begin
    formal_initialized <= 1;
    if (!formal_initialized) assume(!rst_n);
    if (formal_initialized && rst_n) begin
      if (spdm_key_valid) assert(state == SPDM_SESSION_ACTIVE);
      if ($past(rst_n) && $past(spdm_key_valid)) begin
        assert(spdm_key_valid);
        assert(spdm_derived_key == $past(spdm_derived_key));
      end
    end
  end
'''
    experiments = []
    for negative in (False, True):
        name = 'key_changes_after_publish' if negative else 'held_key'
        text = source.read_text().replace('endmodule', assertions + '\nendmodule')
        if negative:
            old = 'SPDM_SESSION_ACTIVE: begin'
            assert text.count(old) == 1
            text = text.replace(old, old + "\n spdm_derived_key <= spdm_derived_key + 1'b1;")
        sv, verilog = build / (name + '.sv'), build / (name + '.v')
        sv.write_text(text)
        run = subprocess.run(['sv2v', '--exclude=Assert', str(ROOT / 'rtl/capcxl_pkg.sv'),
                              str(model), str(sv), '--write=' + str(verilog)], capture_output=True, text=True)
        if run.returncode:
            raise RuntimeError(run.stdout + run.stderr)
        script = (f'read_verilog -formal {verilog}; prep -top capcxl_spdm_engine -flatten; '
                  'async2sync; memory_map; opt_clean; ')
        script += ('sat -seq 40 -set-assumes -prove-asserts -falsify -timeout 90' if negative else
                   'sat -seq 3 -tempinduct -maxsteps 10 -set-assumes -prove-asserts -verify -timeout 90')
        with (build / (name + '.log')).open('w') as log:
            run = subprocess.run(['yosys', '-Q', '-T', '-p', script], stdout=log, stderr=subprocess.STDOUT)
        log = (build / (name + '.log')).read_text()
        marker = 'model found: FAIL!' if negative else 'Induction step proven: SUCCESS!'
        passed = run.returncode == 0 and marker in log
        experiments.append(dict(name=name, expectation_met=passed))
        print(name, passed, flush=True)
    report = dict(passed=all(x['expectation_met'] for x in experiments), experiments=experiments,
                  source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                  abstraction_sha256=hashlib.sha256(model.read_bytes()).hexdigest(),
                  scope='Actual SPDM producer RTL, arbitrary DOE inputs and sampled resets after initial reset; KDF outputs/completion are unconstrained (over-approximation). Published valid/key stay unchanged until reset for every KDF result. Cryptographic correctness and asynchronous analog behavior are not proved.')
    (build / 'proof.json').write_text(json.dumps(report, indent=2) + '\n')
    return int(not report['passed'])


if __name__ == '__main__':
    raise SystemExit(main())
