#!/usr/bin/env python3
# Current user-provided unpacked EXE: tables only. Does not verify positions.
import struct, sys
from pathlib import Path
b=Path(sys.argv[1]).read_bytes(); pe=struct.unpack_from('<I',b,60)[0]; n=struct.unpack_from('<H',b,pe+6)[0]; sz=struct.unpack_from('<H',b,pe+20)[0]; base=struct.unpack_from('<Q',b,pe+48)[0]
sects=[struct.unpack_from('<8sIIII',b,pe+24+sz+40*i) for i in range(n)]
def off(r):
 if r>=base:r-=base
 return next(r-va+f for _,v,va,s,f in sects if va<=r<va+s)
def read(r,fmt):return struct.unpack_from(fmt,b,off(r))
def string(r):
 i=off(r); j=i
 while b[j:j+2]!=b'\0\0':j+=2
 return b[i:j].decode('utf-16le')
for lang,r in [('ja',0x2dfb38),('zt',0x2dfc88),('zc',0x2e0008),('en',0x2dfa58)]:
 assert [string(p) for p in read(r,'<3Q')]==['menu_window.cbg',f'menu_btn_{lang}.cbg',f'midasi_system_{lang}.cbg'];print(lang,hex(r),'PASS')
assert read(0x57e4d0,'<14i')==(0,0,0,110,0,220,0,440,0,550,0,828,0,660)
assert [string(p) for p in read(0x20e140,'<7Q')]==[f'SYSMES_MENU_{i:03d}' for i in (0,1,2,7,5,8,6)]
print('PASS: four localized tables, seven atlas source rows, seven message IDs. Legacy anchor assertion remains unresolved.')
