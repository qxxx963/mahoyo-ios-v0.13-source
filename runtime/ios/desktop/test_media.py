import struct, tempfile, unittest
from pathlib import Path
from types import SimpleNamespace
from media import copy_range, index_member, prepare_media

def member(p, offset, size):
    return SimpleNamespace(archive=p,entry=SimpleNamespace(offset=offset,size=size))

class MediaTests(unittest.TestCase):
    def test_copy_range(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'input';p.write_bytes(b'abcdef');out=Path(d)/'output'
            copy_range(member(p,1,4),out,2);self.assertEqual(out.read_bytes(),b'de')
            with self.assertRaises(ValueError):copy_range(member(p,1,10),out)
            with self.assertRaises(ValueError):copy_range(member(p,1,4),out,5)
    def test_bad_wrapper_and_unsafe_name(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);p=root/'input';p.write_bytes(b'x'*68);m=member(p,0,68)
            for name in ['bad.hw','../bad.mp4','/bad.hw']:
                with self.assertRaises(ValueError):index_member(name,m,root)
    def test_packed_media_without_ffmpeg(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);ogg=(Path(__file__).resolve().parents[1]/'codec-tests'/'synthetic.ogg').read_bytes();header=bytearray(64);struct.pack_into('<I',header,0,64);header[4:6]=b'hw';struct.pack_into('<I',header,8,len(ogg))
            mp4=b'local video placeholder';p=root/'archive';p.write_bytes(b'prefix'+header+ogg+mp4)
            out=root/'output';out.mkdir();m=member(p,6,len(header)+len(ogg));movie=member(p,6+len(header)+len(ogg),len(mp4))
            files=prepare_media({'voice.hw':m,'opening_ja.mp4':movie},out)
            self.assertEqual(files,{'voice.hw':'hfa/voice.hw','opening_ja.mp4':'video/opening_ja.mp4'});self.assertEqual((out/files['opening_ja.mp4']).read_bytes(),mp4)
            self.assertFalse((out/'audio-ios').exists());self.assertFalse((out/'hfa').exists());self.assertEqual(p.read_bytes(),b'prefix'+header+ogg+mp4)
            with self.assertRaises(ValueError):index_member('voice.hw',member(p,6,len(header)+len(ogg)-1),out)
    def test_split_skips_video_but_preserves_map(self):
        with tempfile.TemporaryDirectory() as t:
            root=Path(t);p=root/'archive';p.write_bytes(b'prefix' + b'video bytes');out=root/'metadata';out.mkdir()
            m=member(p,6,11)
            self.assertEqual(prepare_media({'opening_ja.mp4':m},out,copy_video=False),{'opening_ja.mp4':'video/opening_ja.mp4'})
            self.assertFalse((out/'video').exists())
            self.assertEqual(p.read_bytes(),b'prefixvideo bytes')
            self.assertEqual(prepare_media({'opening_ja.mp4':m},out),{'opening_ja.mp4':'video/opening_ja.mp4'})
            self.assertEqual((out/'video'/'opening_ja.mp4').read_bytes(),b'video bytes')
if __name__=='__main__':unittest.main()
