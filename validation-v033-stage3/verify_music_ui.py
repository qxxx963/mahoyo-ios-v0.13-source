"""Check evidence against the uploaded unpacked Steam EXE, not a runtime render test."""
import hashlib, struct, sys
from pathlib import Path
b=Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(b).hexdigest()=='4475cc2f212776868deb6ddd3830390c8693a4172b8835c67608d17ab5463ada'
p=struct.unpack_from('<I',b,60)[0]; n=struct.unpack_from('<H',b,p+6)[0]; o=struct.unpack_from('<H',b,p+20)[0]
sections=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)]
def read(r,n):
    f=next(r-va+f for _,s,va,z,f in sections if va<=r<va+z); return b[f:f+n]
checks=[(0x10ca42,'4469cf89000000','control atlas pitch 137'),(0x10ca49,'41ba3a000000','active source Y=58'),(0x10ca52,'41b872000000','third source Y=114'),(0x10ca5e,'b802000000','normal source Y=2'),(0x10caa2,'418d524f458d4202','source size 137x60'),(0x10caca,'488d0d175717008b34b9','control X table reference'),(0x10cb2f,'c7442420c4030000','control Y=964'),(0x10c847,'446bcf514181c1ac050000','page X=1452+81*oneBasedPage'),(0x10c885,'c744242034000000','page Y=52'),(0x10feb0,'8d5801','page argument is one based'),(0x10fec8,'83fb03','3 pages'),(0x10fe92,'c74424202600000041b9a6050000','left arrow (1446,38)'),(0x10ff5e,'c74424202600000041b9f8060000','right arrow (1784,38)')]
for r,h,msg in checks:
    expected=bytes.fromhex(h);assert read(r,len(expected))==expected,hex(r);print(f'PASS {r:#x} {msg}')
assert struct.unpack('<5i',read(0x2821e8,20))==(118,255,393,531,670)
print('PASS 0x2821e8 control X table = 118,255,393,531,670')
print(f'{len(checks)+1}/{len(checks)+1} checks passed. Anchor arguments only; source-to-destination alignment not verified by execution.')
