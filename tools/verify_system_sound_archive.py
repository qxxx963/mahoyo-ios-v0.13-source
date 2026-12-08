#!/usr/bin/env python3
"""Read the user's original HFA in place; decode each HW payload without exporting assets."""
import argparse, collections, pathlib, struct, subprocess
from hfa import read_index
NAMES=['SSEDecided.hw','SSECancelled.hw','SSEChoiced.hw','SSETurnedPage.hw','SSEUnable.hw','SSEBookDecided.hw','SSEBookChoiced.hw']
def main():
 p=argparse.ArgumentParser();p.add_argument('archives',nargs='+',type=pathlib.Path);a=p.parse_args()
 for path in a.archives:
  with path.open('rb') as f:
   entries,_=read_index(f,path.stat().st_size)
   print(path.name, len(entries), dict(collections.Counter(e.name.rsplit('.',1)[-1].lower() for e in entries)))
   if path.name.lower()!='data00300.hfa':continue
   assert [e.name for e in entries]==NAMES
   for e in entries:
    f.seek(e.offset);hw=f.read(e.size);header,_,payload,frames,rate,channels=struct.unpack_from('<6I',hw)
    assert header==64 and hw[4:6]==b'hw' and payload==len(hw)-64 and hw[64:68]==b'OggS' and rate==48000 and channels==2
    pcm=subprocess.run(['ffmpeg','-v','error','-xerror','-f','ogg','-i','pipe:0','-f','f32le','-acodec','pcm_f32le','pipe:1'],input=hw[64:],capture_output=True,check=True).stdout
    assert pcm and len(pcm)%8==0
    print(f'  {e.name}: HW frames={frames}, decoded frames={len(pcm)//8}, {rate} Hz, {channels} channels; decode OK')
if __name__=='__main__':main()
