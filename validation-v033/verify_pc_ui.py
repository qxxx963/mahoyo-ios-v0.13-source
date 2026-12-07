"""Verify fixed byte signatures in the user's unpacked Steam executable; no game binary distributed."""
import hashlib, struct, sys
from pathlib import Path
b=Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(b).hexdigest()=='4475cc2f212776868deb6ddd3830390c8693a4172b8835c67608d17ab5463ada', 'Different EXE version'
p=struct.unpack_from('<I',b,60)[0]; n=struct.unpack_from('<H',b,p+6)[0]; o=struct.unpack_from('<H',b,p+20)[0]
sections=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)]
checks=[
(0x10cd0c,'8d0c40448d04cf','music row = page*24+cell'),
(0x10cd28,'4469e1440200004183c478','music X step 580, origin 120'),
(0x10cd37,'448d3c5241c1e7054181c78d000000','music Y step 96, origin 141'),
(0x10cd49,'4883f838','56 track bound'),
(0x10cd53,'486bd838','56-byte track record'),
(0x10cdc4,'ba1002000041b848000000','music 528x72 size arguments'),
(0xf19de,'448d7607','save per-cell X offset 7'),
(0xf19e6,'4183c70c','save per-cell Y offset 12'),
(0xf1a96,'81c7dd000000','save secondary rectangle X offset 221'),
(0xf1aa1,'418d4f288d471c','save secondary rectangle 28x40'),
(0xf277a,'418d573c458d4716','detail text arguments 60,22 relative to sub-surface'),
(0xf2ae5,'bae600000041b815000000','detail text arguments 230,21'),
(0xf2dfc,'ba7b04000041b816000000','detail text arguments 1147,22'),
(0xf30d5,'ba46000000448d420f','detail text arguments 70,85'),
]
for r,h,label in checks:
 off=next(r-va+f for _,s,va,z,f in sections if va<=r<va+z); expected=bytes.fromhex(h)
 assert b[off:off+len(expected)]==expected,hex(r)
 print(f'PASS {r:#08x}: {label}')
print(f'{len(checks)}/{len(checks)} signature checks passed; arguments not equivalent to full render verification.')
