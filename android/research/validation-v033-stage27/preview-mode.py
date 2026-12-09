# Usage: python preview-mode.py decoded-RGBA-directory mode-preview.tsv output-directory
# Exact geometry/opacity samples are emitted by preview-mode.cpp. Original HFA cells, fictional background.
from pathlib import Path
import struct,sys
from PIL import Image, ImageDraw, ImageFont
root,tsv,out=map(Path,sys.argv[1:]);out.mkdir(exist_ok=True,parents=True)
def asset(name):
 b=(root/(name+'.cbg.rgba')).read_bytes();w,h=struct.unpack('<II',b[:8]);return Image.frombytes('RGBA',(w,h),b[8:])
ring,atlas=asset('mode_ring_0'),asset('mode_disp')
font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
def f(size):return ImageFont.truetype(font,size,index=2)
rows={}
for line in tsv.read_text().splitlines():
 m,n,i,*v=line.split();rows.setdefault((int(m),int(n)),[]).append((int(i),*map(float,v)))
# Crop the top right of the design frame; all positions remain actual design coordinates.
def sample(m,n,size=(480,216),scale=2,old=False):
 im=Image.new('RGBA',size,'#253645');d=ImageDraw.Draw(im)
 if not old:
  for i,x,y,w,h,dx,dy,dw,dh,a,rot in rows[m,n]:
   if a<=0 or dw<=0 or dh<=0:continue
   src=ring if i==0 else atlas;c=src.crop((int(x),int(y),int(x+w),int(y+h))).resize((max(1,round(dw*scale)),max(1,round(dh*scale))),Image.Resampling.LANCZOS)
   c.putalpha(c.getchannel('A').point(lambda v:round(v*a)));c=c.rotate(-rot,Image.Resampling.BICUBIC,expand=True)
   cx=(dx+dw/2-1680)*scale;cy=(dy+dh/2)*scale
   im.alpha_composite(c,(round(cx-c.width/2),round(cy-c.height/2)))
 return im
W,H=1440,1060;canvas=Image.new('RGB',(W,H),'#15202a');d=ImageDraw.Draw(canvas)
d.text((44,30),'Build 358  |  原版阅读状态图标',font=f(38),fill='#e8f0f4');d.text((44,91),'真实 PC HFA 贴图 · 右上角局部放大 · C++ 实际动画参数静态合成',font=f(23),fill='#a6bac9')
for x,title,old in [(44,'旧版 Build 357：无模式图标',True),(740,'新版 Build 358：自动阅读',False)]:
 d.rounded_rectangle((x,155,x+656,475),radius=16,fill='#20313e',outline='#4a6273',width=2);d.text((x+24,174),title,font=f(26),fill='white');im=sample(0,20,old=old);canvas.paste(im,(x+88,230),im);d.text((x+24,445),'画面右上角（放大展示）',font=f(17),fill='#a6bac9')
d.text((44,515),'自动阅读：旋转环进入、保持、渐隐',font=f(28),fill='white')
for j,(n,label) in enumerate([(20,'约 0.33 秒'),(120,'2.00 秒'),(150,'2.50 秒'),(180,'3.00 秒')]):
 x=44+350*j;im=sample(0,n).resize((308,139),Image.Resampling.LANCZOS);canvas.paste(im,(x,572),im);d.text((x,729),label,font=f(22),fill='#d2e2eb')
d.text((44,786),'快进：双箭头保持显示，旋转环持续转动',font=f(28),fill='white')
im=sample(1,120);canvas.paste(im,(44,834),im);d.text((570,860),'使用 mode_disp.cbg 与 mode_ring_0.cbg',font=f(24),fill='#e1eaf0');d.text((570,908),'快进速度字为移植适配，非已确认 PC 参数。',font=f(21),fill='#adc1ce');d.text((570,948),'示意背景，并非原版或 iPhone 实机截图。',font=f(21),fill='#adc1ce')
canvas.save(out/'compare_reading_mode.jpg',quality=94)
# Original atlas sheet, unscaled cell boundaries preserved by not modifying pixels.
board=Image.new('RGB',(780,390),'#253645');d=ImageDraw.Draw(board);d.text((28,16),'PC HFA 原版状态资源',font=f(28),fill='white');d.text((28,63),'mode_disp.cbg · 432×80',font=f(19),fill='#ccdbe5');board.paste(atlas,(28,98),atlas)
for i,name in enumerate(['mode_ring_0','mode_ring_1']):
 a=asset(name);x=28+i*360;d.text((x,187),name+'.cbg · 176×176',font=f(18),fill='#ccdbe5');board.paste(a,(x,212),a)
board.save(out/'native_reading_mode_assets.png')
