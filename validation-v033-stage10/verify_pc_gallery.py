#!/usr/bin/env python3
"""Verify original PC CG page counts and resource initialization on the supplied unpacked EXE."""
import hashlib, struct, sys
from pathlib import Path
b=Path(sys.argv[1]).read_bytes()
p=struct.unpack_from('<I',b,60)[0]
assert b[p:p+4]==b'PE\0\0'
n=struct.unpack_from('<H',b,p+6)[0]; o=struct.unpack_from('<H',b,p+20)[0]
sections=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)]
def off(r):return next(r-va+f for _,s,va,z,f in sections if va<=r<va+z)
def data(r,n):return b[off(r):off(r)+n]
print('SHA256',hashlib.sha256(b).hexdigest())
counts=struct.unpack('<21h',data(0x20d628,42));assert counts==(20,)*20+(1,);print('RVA 0x20D628:',counts,'total',sum(counts))
# RIP-relative LEA instructions from gallery initialization (all 7 bytes).
refs=[(0x20741,'BG_load.cbg'),(0x2074f,'cg_page_btn_ja.cbg'),(0x2075d,'cg_title_ja.cbg'),(0x2076b,'kusa1.cbg'),(0x20779,'kusa2.cbg'),(0x20787,'cg_nodata_ja.cbg'),(0x20795,'cg_page_win.cbg'),(0x207a3,'cg_cursol.cbg'),(0x207bf,'08_02_help_ja_2.cbg'),(0x2083e,'cg_page_btn_zc.cbg'),(0x2084c,'cg_title_zc.cbg'),(0x20868,'cg_nodata_zc.cbg')]
for r,name in refs:
 ins=data(r,7);assert ins[0] in (0x48,0x4c) and ins[1]==0x8d and ins[2]&0xc7==5
 target=r+7+struct.unpack_from('<i',ins,3)[0];expected=name.encode('utf-16le')+b'\0\0';assert data(target,len(expected))==expected
 print(f'RVA {r:#x} -> {target:#x} {name} OK')
# Count-table access in the drawing/setup loop: LEA then signed 16-bit load.
assert data(0x1fa4b,7)==bytes.fromhex('48 8d 0d d6 db 1e 00')
assert data(0x1fa60,3)==bytes.fromhex('0f bf 00')
print('PASS: 21 page counts, 12 resource references and count-table load signatures')
# Ten 16-byte constant loads, written consecutively to the stack, passed to 0x24D20.
addresses=[0x286040,0x286050,0x286870,0x286880,0x286890,0x2868f0,0x286900,0x2869a0,0x2869b0,0x2869c0]
loads=[0x425c,0x4268,0x427b,0x4289,0x4297,0x42a5,0x42b3,0x42c1,0x42cf,0x42dd]
for r,a in zip(loads,addresses):
 ins=data(r,8);assert ins[:3]==b'\x66\x0f\x6f' and r+8+struct.unpack_from('<i',ins,4)[0]==a
coords=struct.unpack('<40i',b''.join(data(a,16) for a in addresses));assert coords==tuple(v for i in range(20) for v in (360*(i%5),216*(i//5)))
assert data(0x42f1,5)==bytes.fromhex('e8 2a 0a 02 00')
for r in [0x22dcb,0x2314b,0x2379b]:assert data(r,4)==bytes.fromhex('41 83 c4 32') and data(r+4,7)==bytes.fromhex('41 81 c5 aa 00 00 00')
print('PASS: 20 PC grid coordinate pairs; 3 animation paths apply (+50,+170)')
