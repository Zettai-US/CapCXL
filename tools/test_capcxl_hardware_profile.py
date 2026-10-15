#!/usr/bin/env python3
"""Profile selection must fail closed on unsupported capacity or image pins."""
import json
from pathlib import Path
import tempfile
import unittest
from capcxl_hardware_profile import DEFAULT, load_profile


class Profiles(unittest.TestCase):
    def load(self,value):
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'profile.json'
            path.write_text(json.dumps(value))
            return load_profile(path)

    def test_legacy_default_unchanged(self):
        p=load_profile()
        self.assertEqual(p['capacity_bytes'],2**32)
        self.assertEqual(p['rbf_sha256'],DEFAULT['rbf_sha256'])
        self.assertEqual(p,self.load(p))

    def test_full_physical_capacity_is_explicit(self):
        p=self.load(dict(DEFAULT,capacity_bytes=2**35))
        self.assertEqual(p['capacity_bytes'],2**35)
        self.assertNotEqual(p['profile_sha256'],load_profile()['profile_sha256'])

    def test_malformed_or_unreviewed_profiles_rejected(self):
        for field,value in [('capacity_bytes',2**36),('capacity_bytes',2**32+1),
                ('capacity_bytes',True),('hpa',-2**28),('hpa',2**52),
                ('hpa',0x4080000001),('controlled_lab_review',False),
                ('rbf_sha256','missing'),('image','../foreign.rbf'),('card_serial','other')]:
            with self.subTest(field=field,value=value), self.assertRaises(ValueError):
                self.load(dict(DEFAULT,**{field:value}))


if __name__=='__main__':
    unittest.main()
