"""Verify resource-name RVAs in the user-supplied unpacked PC executable.
These are string locations, not proof of a draw call or layout."""
import sys,struct,hashlib
from pathlib import Path
b=Path(sys.argv[1]).read_bytes();p=struct.unpack_from('<I',b,60)[0];n=struct.unpack_from('<H',b,p+6)[0];o=struct.unpack_from('<H',b,p+20)[0]
sections=[struct.unpack_from('<8sIIII',b,p+24+o+i*40) for i in range(n)]
def off(r):return next(r-va+f for _,s,va,z,f in sections if va<=r<va+z)
rows=[(0x228530,'back_title_ja.cbg'),(0x228558,'back_title_en.cbg'),(0x228580,'back_title_zc.cbg'),(0x2285a8,'back_title_zt.cbg'),(0x2285d0,'qload_frame_ja.cbg'),(0x2285f8,'qload_frame_en.cbg'),(0x228620,'qload_frame_zc.cbg'),(0x228648,'qload_frame_zt.cbg'),(0x228670,'04_02_help_ja_2.cbg'),(0x228698,'04_02_help_en_2.cbg'),(0x2286c0,'04_02_help_zc_2.cbg'),(0x2286e8,'04_02_help_zt_2.cbg'),(0x228710,'back_win.cbg'),(0x228730,'back_cursor.cbg'),(0x228750,'back_cv.cbg'),(0x228768,'voice_icon.cbg'),(0x228788,'scroll_bar.cbg')]
print('SHA256',hashlib.sha256(b).hexdigest())
for r,name in rows:
 raw=(name+'\0').encode('utf-16le');assert b[off(r):off(r)+len(raw)]==raw,(hex(r),name);print(hex(r),name,'OK')
print('PASS',len(rows),'resource-name strings; not layout verification')
