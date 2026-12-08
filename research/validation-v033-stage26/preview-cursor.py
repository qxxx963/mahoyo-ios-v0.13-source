# Usage: python preview-cursor.py DIRECTORY_WITH_DECODED_RGBA OUTPUT_DIRECTORY
# Local illustration only; the source package contains no original art/font.
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import struct,sys
root,out=map(Path,sys.argv[1:]);out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
def f(size): return ImageFont.truetype(font,size,index=2)
def asset(name):
 b=(root/(name+'.cbg.rgba')).read_bytes(); w,h=struct.unpack('<II',b[:8]);return Image.frombytes('RGBA',(w,h),b[8:])
line,page=asset('lineBreak_a'),asset('pageBreak_a')
def cell(p,i,old=False):
 w=60 if p else 45;y=(i//20)*(50 if p else 56);h=56 if old else 44 if not p and i>=20 else 45; x=i%20*w
 return (page if p else line).crop((x,y,x+w,y+h))
canvas=Image.new('RGB',(1440,900),'#17212d');d=ImageDraw.Draw(canvas)
d.text((44,30),'Build 357  |  阅读光标还原',font=f(37),fill='#e9f1f6')
d.text((44,91),'真实 PC HFA 贴图 • 静态裁切与透明度演示 • 不是实机截图',font=f(23),fill='#9fb5c3')
for x,title,sub in [(44,'旧版 Build 356','单一行末光标 / 45×56 裁切'),(740,'新版 Build 357','区分行末与翻页 / 正确有效帧')]:
 d.rounded_rectangle((x,158,x+656,560),radius=16,fill='#263744',outline='#4c6273',width=2);d.text((x+26,178),title,font=f(28),fill='white');d.text((x+26,224),sub,font=f(20),fill='#b9cbd4')
 for row in range(2):
  y=292+row*130;d.text((x+24,y+25),'夜色中，风声依旧。',font=f(29),fill='#e5edf1')
  c=cell(row==1 and x==740,26,old=x==44);c=c.resize((c.width*2,c.height*2),Image.Resampling.NEAREST);canvas.paste(c,(x+410,y),c);d.text((x+24,y+69),('行末等待' if not row else '翻页等待'),font=f(18),fill='#9fb5c3')
d.text((44,608),'新版光标淡入（60 Hz 参考，约 167 ms）',font=f(27),fill='white')
for i,(ms,alpha) in enumerate([(0,0),(50,.30),(100,.60),(167,1)]):
 x=44+i*350;d.rounded_rectangle((x,666,x+310,846),radius=12,fill='#263744');c=cell(True,26);c=c.resize((c.width*2,c.height*2),Image.Resampling.NEAREST);c.putalpha(c.getchannel('A').point(lambda v:round(v*alpha)));canvas.paste(c,(x+95,682),c);d.text((x+18,790),f'{ms} ms  ·  {alpha*100:.0f}%',font=f(23),fill='#e9f1f6')
canvas.save(out/'compare_reading_cursor.jpg',quality=93)
