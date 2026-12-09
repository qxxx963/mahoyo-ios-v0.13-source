"""Verify PC EXE configuration asset pointers. Does NOT establish screen positions."""
import hashlib, struct, sys
from pathlib import Path
b=Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(b).hexdigest()=='4475cc2f212776868deb6ddd3830390c8693a4172b8835c67608d17ab5463ada'
p=struct.unpack_from('<I',b,60)[0]; n=struct.unpack_from('<H',b,p+6)[0]; o=struct.unpack_from('<H',b,p+20)[0]
sections=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)]
def offset(r): return next(r-va+f for _,s,va,z,f in sections if va<=r<va+z)
def string(ptr):
    f=offset(ptr-0x140000000); end=f
    while b[end:end+2]!=b'\0\0' and end-f<256: end+=2
    return b[f:end].decode('utf-16le')
patterns=['bg_backlog','conf_frame','btn_base0_{l}','btn_base1_{l}','conf_line','conf_manual1_{l}','conf_title_{l}','panel1_{l}','panel4_{l}','btn_base2_{l}','panel3_{l}','btn_default_{l}','face_off_{l}','face_on_{l}','face2_off_{l}','face2_on_{l}','mode1','btn_base3','conf_band','conf_sbtn','conf_sbar','conf_sbar2','conf_stxt2','conf_stxt01_{l}','conf_stxt2_{l}','face_cursor','acursor01','btn_base4_{l}','02_01_help_{l}_2','02_05_help_{l}_2']
for lang,rva in [('zt',0x2f4e80),('zc',0x2f4f80),('en',0x2f5080),('ja',0x2f5180)]:
    for i,pattern in enumerate(patterns):
        value=string(struct.unpack_from('<Q',b,offset(rva+8*i))[0]); expected=pattern.format(l=lang)+'.cbg';assert value==expected,(lang,i,value,expected)
        print(f'PASS {rva+8*i:#x} {value}')
print('PASS: 120/120 configuration asset pointers; no PC drawing coordinates verified.')
