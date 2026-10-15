#!/usr/bin/env python3
"""Fault-inject the capacity flash controller; every remote command is mocked."""
from contextlib import redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import runpy
import shlex
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

SCRIPT=Path(__file__).with_name('flash_capcxl_capacity.py')
OLD='capcxl_spd_20261012_s10_agib023_450mhz.rbf'
NEW='capcxl_mock_capacity.rbf'
FACTORY='ia780i_cardtest01_bbrev1_pwr_v1.0.rbf'


class FlashOrder(unittest.TestCase):
    def exercise(self,fault=None):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);package=root/'package';package.mkdir()
            image=package/NEW;image.write_bytes(b'Mock only; never a programming payload')
            if fault=='overflow':
                with image.open('r+b') as f:f.truncate(25*2**20)
            digest=hashlib.sha256(image.read_bytes()).hexdigest()
            review=package/'acceptance-review.json'
            review.write_text(json.dumps(dict(approved_for_controlled_hardware_test=True,
                                              physical_capacity_bytes=2**35)))
            (package/'assembly.json').write_text(json.dumps(dict(state='PACKAGED',
                physical_timing_passed=True,review_sha256=hashlib.sha256(review.read_bytes()).hexdigest(),
                artifacts=[dict(file=str(image),bytes=image.stat().st_size,sha256=digest)])))
            before={OLD:dict(name=OLD,offset=122093568,size=21442560,priority=-1,slot=4),
                FACTORY:dict(name=FACTORY,offset=33554432,size=42196992,priority=1,slot=1),
                'neighbor.rbf':dict(name='neighbor.rbf',offset=146305024,size=14708736,priority=-1,slot=5)}
            preflight=root/'preflight.json'
            preflight.write_text(json.dumps(dict(card_serial='9100125',current_image=FACTORY,
                native_image=OLD,native_sha256='1'*64,entries=before,
                factory_bdf='0000:15:00.0',boot_id='mock-boot')))
            state={k:dict(v) for k,v in before.items()};calls=[]
            def remote(argv,**kw):
                self.assertEqual(argv[0],'ssh','Every external command must be mocked')
                if '6787p' in argv:
                    calls.append('host-check')
                    return subprocess.CompletedProcess(argv,int(fault=='boot'),'mock idle','')
                cmd=shlex.split(argv[-1]);self.assertEqual(cmd[:4],['sudo','-S','-p',''])
                self.assertEqual(cmd[4:7],['docker','exec','capcxl-capacity-usb017'])
                tool=cmd[7:];text=''
                if tool[0]=='bw_card_list':
                    text=json.dumps([dict(serial_number='9100125')])
                elif tool[0]=='sha256sum':
                    backup='/rollback/' in tool[1]
                    value='1'*64 if backup else digest
                    if fault==('backup' if backup else 'candidate'):value='0'*64
                    text=value+'  '+tool[1]
                elif tool[0]=='bw_bmc_fpga_load':
                    action=tool[4:] if '--json' in tool else tool[3:]
                    verb=action[0];calls.append(verb)
                    if verb=='current':data=dict(current_image='foreign.rbf' if fault=='factory' else FACTORY)
                    elif verb=='table':
                        data=dict(table=list(state.values()))
                        if fault=='neighbor' and NEW in state:state['neighbor.rbf']['offset']+=65536
                    elif verb=='hash':
                        name=action[1]
                        value='1'*64 if name==OLD else '2'*64 if name==FACTORY else digest
                        if fault=='readback' and name==NEW:value='0'*64
                        text=value+' '+name
                    elif verb=='delete':del state[action[1]];data={}
                    elif verb=='program':
                        self.assertEqual(action[-3:],['-p','-1','-d'])
                        state[NEW]=dict(name=NEW,offset=122093568,size=image.stat().st_size,priority=-1,slot=4);data={}
                    elif verb=='priority':
                        self.assertEqual(action[1:],['0',NEW]);state[NEW]['priority']=0;data={}
                    else:raise AssertionError(verb)
                    if verb!='hash':text=json.dumps(dict(status=True,data=data))
                else:raise AssertionError(tool)
                return subprocess.CompletedProcess(argv,0,text,'')
            argv=[str(SCRIPT),'--package',str(package),'--preflight',str(preflight),
                '--container','capcxl-capacity-usb017','--output',str(root/'evidence')]
            failed=False
            with patch.object(sys,'argv',argv),patch.object(sys,'stdin',io.StringIO('mock-password\n')),\
                 patch('subprocess.run',remote),redirect_stdout(io.StringIO()):
                try:runpy.run_path(str(SCRIPT),run_name='__main__')
                except RuntimeError:failed=True
            self.assertEqual(failed,fault is not None)
            if fault in ('overflow','candidate','backup','factory','boot'):
                self.assertNotIn('delete',calls)
                self.assertNotIn('program',calls)
            if fault:
                self.assertNotIn('priority',calls)
            else:
                self.assertLess(calls.index('delete'),calls.index('program'))
                self.assertLess(calls.index('program'),calls.index('priority'))
                self.assertTrue(json.loads((root/'evidence/flash-verified.json').read_text())['flash_sha256_verified'])

    def test_verified_order(self):self.exercise()
    def test_failures_never_select_unverified_image(self):
        for fault in ('overflow','candidate','backup','factory','boot','readback','neighbor'):
            with self.subTest(fault=fault):self.exercise(fault)


if __name__=='__main__':unittest.main()
