import hashlib,struct,sys,re
from pathlib import Path
b=Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(b).hexdigest()=="4475cc2f212776868deb6ddd3830390c8693a4172b8835c67608d17ab5463ada"
p=struct.unpack_from('<I',b,60)[0];n=struct.unpack_from('<H',b,p+6)[0];o=struct.unpack_from('<H',b,p+20)[0]
ss=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)]
def read(r,n):
 f=next(r-va+f for _,s,va,z,f in ss if va<=r<va+z);return b[f:f+n]
header=(Path(__file__).resolve().parent.parent/'ios/MusicNative.h').read_text()
rows=[tuple(map(int,x.split(','))) for x in re.findall(r'^ \{([0-9,]+)\},$',header,re.M)]
assert len(rows)==56
for i,row in enumerate(rows):
 r=struct.unpack('<14i',read(0x57f620+i*56,56));assert row==(r[0],r[1]-9,r[5],r[6],r[8],r[9],r[10],r[13]);assert r[7]==22+row[1] and r[11]==21 and r[12]==0
for a,f in [(0x2856fc,972),(0x2856ec,952),(0x2856e8,932),(0x2856cc,832)]:assert struct.unpack('<f',read(a,4))[0]==f
for a,h in [(0x10e057,'c744242846000000'),(0x10e0d4,'c744242838000000'),(0x10e0dc,'c7442420f4010000')]:assert read(a,len(bytes.fromhex(h)))==bytes.fromhex(h)
print('PASS: 56 native title/composer rows, 4 position constants, 3 crop dimensions')
