from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import struct,sys
A=Path(sys.argv[1]);O=Path(sys.argv[2]);O.mkdir(parents=True,exist_ok=True)
def art(n):
 b=(A/(n+'.cbg.rgba')).read_bytes();return Image.frombytes('RGBA',struct.unpack('<II',b[:8]),b[8:])
def font(n):return ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc',n,index=2)
def put(c,img,x,y,w=None,h=None):
 if w is not None: img=img.resize((round(w),round(h)),Image.Resampling.LANCZOS)
 c.alpha_composite(img,(round(x),round(y)))
rows=['（示例）窗外的风渐渐停了。\n她没有回答，只是望着远处。','（示例）「我们走吧。」\n两人一同离开了房间。','（示例）天空已经暗了下来。\n街道的灯光在夜色中亮起。']
frame=art('back_win').crop((32,8,1754,270));voice=art('voice_icon');jump=art('back_cursor');rail=art('scroll_bar');guide=art('04_02_help_zc_2')
for new in (False,True):
 c=Image.new('RGBA',(1920,1080),(8,14,24,255));put(c,art('bg_backlog'),0,0);put(c,art('back_title_zc'),0,0)
 if new:put(c,guide,0,0)
 d=ImageDraw.Draw(c)
 for i,t in enumerate(rows):
  y=130+i*258;put(c,frame,88,y,1744,222);d.multiline_text((115,y+25),t,font=font(36),fill='white',spacing=8)
  x=115;put(c,voice.crop((16,32,87,95)),x,y+151,60,53)
  if new:put(c,jump,x+90,y+151,60,60)
  else:
   d.text((x+60,y+158),'重播语音   回到此处',font=font(30),fill='#a0e5ff')
 if new:
  put(c,rail.crop((0,0,44,944)),1860,100,44,810);put(c,rail.crop((44,8,72,160)),1868,772,28,130)
 else:
  d.rectangle((1430,956,1820,1042),fill='#253044',outline='#a69a74',width=2);d.text((1625,999),'Back',font=font(36),anchor='mm',fill='#e9e4d0')
 c.convert('RGB').save(O/('history_build343.png' if new else 'history_build342.png'))
can=Image.new('RGB',(1920,650),'#14212b');d=ImageDraw.Draw(can)
for i,(label,file) in enumerate([('Build 342 · 旧版布局示意','history_build342.png'),('Build 343 · 原版素材改进示意','history_build343.png')]):
 d.text((20+i*960,10),label,font=font(26),fill='white');can.paste(Image.open(O/file).resize((960,540),Image.Resampling.LANCZOS),(i*960,50))
d.text((20,603),'相同虚构示例文本；真实贴图静态合成，非真机截图。正文位置及字号仍为示意。',font=font(25),fill='#c9dbe2');can.save(O/'compare_history.jpg',quality=94)
# Focused original atlas evidence.
c=Image.new('RGBA',(1400,580),'#14212b');d=ImageDraw.Draw(c)
d.text((20,14),'PC 原版历史记录资源（局部放大）',font=font(28),fill='white')
put(c,guide.crop((1420,0,1920,40)),20,65,1000,80)
put(c,voice.crop((0,0,200,128)),20,165,300,192);put(c,jump,390,220,100,100)
put(c,rail.crop((0,0,72,944)),580,155,32,420)
put(c,art('qload_frame_zc'),760,170,480,324)
d.text((20,380),'语音图标',font=font(24),fill='white');d.text((350,380),'回溯箭头',font=font(24),fill='white');d.text((620,510),'滚动条',font=font(24),fill='white');d.text((810,510),'快捷回溯框（尚未接入）',font=font(24),fill='white');c.convert('RGB').save(O/'native_history_assets.jpg',quality=95)
