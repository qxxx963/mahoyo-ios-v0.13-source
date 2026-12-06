import struct, tempfile, unittest
from pathlib import Path
from types import SimpleNamespace
from prepare import dimensions, prefix
class PrepareTests(unittest.TestCase):
    def test_cbg_dimensions_and_truncation(self):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)/'sample';p.write_bytes(b'CompressedBG_MT\0'+struct.pack('<4I',1920,1080,8,32))
            m=SimpleNamespace(archive=p,entry=SimpleNamespace(offset=0,size=32))
            self.assertEqual(dimensions(m),(1920,1080))
            with self.assertRaises(ValueError):prefix(m,33)
    def test_mzp_dimensions(self):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)/'sample';header=bytearray(24);header[:6]=b'mrgd00';struct.pack_into('<3H',header,6,2,0,0)
            desc=bytearray(16);struct.pack_into('<6H',desc,0,64,64,64,64,1,1);p.write_bytes(header+desc)
            m=SimpleNamespace(archive=p,entry=SimpleNamespace(offset=0,size=40))
            self.assertEqual(dimensions(m),(64,64))
if __name__=='__main__':unittest.main()
