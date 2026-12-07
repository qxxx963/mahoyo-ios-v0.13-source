#!/usr/bin/env python3
"""Check the Steam 1.1 native music table, statically, against the three-page mapping.
Pass your own WoH.steam.exe. No executable or assets are distributed or run.
"""
import struct, sys, collections
from pathlib import Path
b=Path(sys.argv[1]).read_bytes()
assert b[:2]==b'MZ'
p=struct.unpack_from('<I',b,0x3c)[0]
assert b[p:p+4]==b'PE\0\0'
n=struct.unpack_from('<H',b,p+6)[0]; opt=struct.unpack_from('<H',b,p+20)[0]
sections=[]
for i in range(n):
    _,size,va,raw,off=struct.unpack_from('<8sIIII',b,p+24+opt+i*40)
    sections.append((va,raw,off))
def rva(r):
    for va,raw,off in sections:
        if va<=r<va+raw:return off+r-va
    raise ValueError('RVA not file backed')
slots=set(); counts=collections.Counter(); ids=set()
for row in range(56):
    off=rva(0x57f620+row*56); track,atlas=struct.unpack_from('<ii',b,off); x,y=struct.unpack_from('<ii',b,off+20)
    assert 1<=track<=65 and track not in ids and 9<=atlas<=11 and x in (0,528) and y%72==0 and 0<=y<=936
    page,cell=atlas-9,x//528*14+y//72
    assert 0<=cell<24 and (page,cell) not in slots
    ids.add(track);slots.add((page,cell));counts[page]+=1
    print(f'row {row:02}: BGM {track:02} page {page+1}, cell {cell:02}, crop {x},{y},528,72')
assert list(counts[i] for i in range(3))==[23,24,9]
print('PASS: 56 unique original Steam music rows / 3 pages, counts 23 / 24 / 9')
