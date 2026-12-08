"""Validate against the user's unpacked PC executable; no copyrighted binary included."""
import pathlib,struct,sys,hashlib
b=pathlib.Path(sys.argv[1]).read_bytes();p=struct.unpack_from('<I',b,60)[0];n=struct.unpack_from('<H',b,p+6)[0];o=struct.unpack_from('<H',b,p+20)[0];S=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)];base=0x140000000
print('SHA256:',hashlib.sha256(b).hexdigest())
def off(r):return next(r-va+f for _,s,va,z,f in S if va<=r<va+z)
def string(a):
 p=off(a-base);q=p
 while b[q:q+2]!=b'\0\0' and q-p<200:q+=2
 return b[p:q].decode('utf-16le')
for l,a in [('zc',0x2e43a8),('zt',0x2e4568),('ja',0x2e4808),('en',0x2e4aa8)]:
 names=[string(x) for x in struct.unpack_from('<6Q',b,off(a))]
 expected=['title_bg1.cbg',f'title_titlelogo_{l}.cbg',f'title_menu_{l}.cbg',f'extra_menu_{l}.cbg','acursor01.cbg','title_since.cbg']
 assert names==expected,(l,names); print(l,hex(a),names)
for r,h in [(0x118f4f,'41b9e0010000'),(0x118f58,'c744242054000000'),(0x119015,'83ed58')]:
 s=bytes.fromhex(h);assert b[off(r):off(r)+len(s)]==s;print(hex(r),h)
print('PASS 24 title resource references + 3 instruction checks. These do not prove absolute screen positions.')
