from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import struct,functools,sys
O=Path(sys.argv[1]);O.mkdir(exist_ok=True,parents=True)
paths=[Path(p) for p in sys.argv[3:]]
@functools.lru_cache(None)
def art(n):
 p=next(p/(n+'.cbg.rgba') for p in paths if (p/(n+'.cbg.rgba')).exists());b=p.read_bytes();return Image.frombytes('RGBA',struct.unpack('<II',b[:8]),b[8:])
@functools.lru_cache(None)
def font(n):return ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',n)
def put(im,n,box,crop=None,alpha=1):
 a=art(n);a=a.crop(crop) if crop else a.copy();x,y,w,h=map(int,box)
 if a.size!=(w,h):a=a.resize((w,h),Image.Resampling.LANCZOS)
 if alpha!=1:a.putalpha(a.getchannel('A').point(lambda x:round(x*alpha)))
 im.alpha_composite(a,(x,y))
def text(im,s,xy,size=24,fill='#f0ebd9',anchor=None):ImageDraw.Draw(im).text(xy,s,font=font(size),fill=fill,anchor=anchor)
def store(c,n):c.convert('RGB').save(O/n)
def menu(new,ms):
 c=Image.new('RGBA',(1920,1080));put(c,'title_bg1',(0,0,1920,1080));t=min(ms/300,1);c.alpha_composite(Image.new('RGBA',c.size,(0,0,0,round(255*.42*t))));put(c,'menu_window',(1220,0,*art('menu_window').size),alpha=t)
 x=round(1360+(1 if new else -1)*100*(1-t)**2);put(c,'midasi_system_zc',(x,32,*art('midasi_system_zc').size),alpha=t)
 for i,(sy,y,h) in enumerate([(0,89,110),(110,199,110),(220,309,110),(330,419,110),(550,529,110),(660,829,148)]):
  alpha=t if i==5 else min(1,max(0,(ms-100-15*i)/125))**2
  put(c,'menu_btn_zc',(1281,y,430,h),(860,sy,1290,sy+h),alpha)
 return c
sample=Path(sys.argv[2]).read_text()
def save(new,occupied):
 c=Image.new('RGBA',(1920,1080));put(c,'BG_load',(0,0,1920,1080));put(c,'title_zc',(0,0,1920,76),(0,76,1920,152))
 for k in range(20):
  x,y=210+305*(k%5),50+180*(k//5);sel=k==12;exists=sel and occupied;sx=8 if sel else 552;put(c,'thumb_frame',(x,y,272,180),(sx,12,sx+272,192));sx=0 if exists else 252 if sel else 0;sy=144 if exists else 0;put(c,'thumbnail_zc',(x+15,y+32,248,140),(sx,sy,sx+248,sy+140));text(c,f'No.{k+1:03}',(x+16,y+4),22)
 put(c,'save_win',(220,778,1480,196),(40,256,1520,480))
 if new:
  text(c,'No.013',(242,782),28)
  if not occupied:text(c,'无数据',(410,782),28)
  else:
   text(c,'2026/12/07 13:00:00',(1678,800),28,anchor='rm');d=ImageDraw.Draw(c);line='';lines=[]
   for ch in sample:
    if d.textlength(line+ch,font=font(36))>1412:lines.append(line);line=ch
    else:line+=ch
   if line:lines.append(line)
   for i,l in enumerate(lines[:2]):text(c,l,(254,838+i*47),36)
 else:
  text(c,'13  ·  存档' if occupied else '13  ·  空白',(280,782),28)
  if occupied:text(c,'2026/12/07 13:00:00',(450,782),28)
  else:text(c,'NO DATA',(290,848),32)
 put(c,'02_01_help_zc_2',(1818,0,102,40),(1818,0,1920,40));put(c,'save_page_btn_zc',(38,880,128,72),(1152,0,1280,72))
 for k in range(6):
  sy=96 if k==0 else 0;put(c,'save_page_btn_zc',(443+195*k,986,80,72),(128*k,sy,128*k+80,sy+72))
 for x,sx in [(220,0),(1640,84)]:put(c,'save_page_win',(x,996,84,84),(sx,0,sx+84,84))
 return c
def compare(a,b,n,heading,note):
 im=Image.new('RGB',(1600,570),'#18222d');text(im,heading,(24,10),27);text(im,'Build 348 · 旧源码布局',(24,52),20);text(im,'Build 349 · 新源码布局',(812,52),20)
 for x,p in [(24,a),(812,b)]:im.paste(Image.open(O/p).convert('RGB').resize((768,432),Image.Resampling.LANCZOS),(x,82))
 text(im,note,(24,537),19);im.save(O/n,quality=94)
for key,occupied in [('empty',False),('occupied',True)]:
 for new in [False,True]:store(save(new,occupied),f'save_{key}_build{349 if new else 348}.png')
 compare(f'save_{key}_build348.png',f'save_{key}_build349.png',f'compare_save_{key}.jpg','存档详情 · '+('测试记录' if occupied else '空白存档'),'真实 PC 贴图静态合成；测试记录文本与日期为演示数据，不是原版剧情或实机截图。')
for new in [False,True]:store(menu(new,150),f'menu_150ms_build{349 if new else 348}.png')
store(menu(True,300),'menu_build349.png')
compare('menu_150ms_build348.png','menu_150ms_build349.png','compare_menu_motion.jpg','系统菜单 · 进入动画第150ms','真实贴图静态合成，背景为标题演示；动画方向仍为推断，非 PC 实机截图。')
