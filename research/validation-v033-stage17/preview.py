from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import struct
R=Path('/mnt/data/research_v033/rgba');O=Path('/mnt/data/v033_stage17');O.mkdir(exist_ok=True)
def art(n):
 b=(R/(n+'.cbg.rgba')).read_bytes();return Image.frombytes('RGBA',struct.unpack('<II',b[:8]),b[8:])
def font(n):return ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',n)
def put(c,a,x,y):
 # clip offscreen before compositing
 l=max(0,-x);t=max(0,-y);r=min(a.width,c.width-x);b=min(a.height,c.height-y)
 if r>l and b>t:c.alpha_composite(a.crop((l,t,r,b)),(x+l,y+t))
def gallery(deco):
 c=art('BG_load').copy()
 if deco:
  put(c,art('kusa1'),1352,-114);put(c,art('kusa2'),1640,168)
 put(c,art('cg_title_zc'),60,0);put(c,art('08_02_help_zc_2'),0,0)
 a=art('cg_nodata_zc').crop((8,8,352,205));p=art('cg_page_btn_zc');ar=art('cg_page_win')
 for i in range(20):put(c,a,50+360*(i%5),170+216*(i//5))
 put(c,art('cg_cursol'),54,174)
 for i in range(21):
  y=78 if i==0 else 156;put(c,p.crop((20+77*i,y,97+77*i,y+78)).resize((76,78)),90+76*i,90)
 for i,x in enumerate([8,1690]):put(c,ar.crop((80*i,0,80*i+80,76)),x,90)
 return c.convert('RGB')
def pair(a,b,path,labels,note):
 im=Image.new('RGB',(1920,650),'#111e29');d=ImageDraw.Draw(im)
 for i,(src,label) in enumerate(zip([a,b],labels)):
  d.text((i*960+20,12),label,font=font(28),fill='white');im.paste(src.resize((960,540),Image.Resampling.LANCZOS),(i*960,55))
 d.text((20,608),note,font=font(22),fill='#c9dbe2');im.save(O/path,quality=94)
a,b=gallery(False),gallery(True);b.save(O/'gallery_build348.png');pair(a,b,'compare_gallery_decor.jpg',['Build 347 · 未接入装饰','Build 348 · 原版装饰'], '真实 PC HFA 贴图；装饰位置参考 knife 主机逆向，非 PC 实机截图。')
# HFA supplied in this session contains UI/title art, not the selected story CG archive.
# Use actual title background strictly as a geometry demonstration, not a fake gallery unlock.
image=art('title_bg1').convert('RGB');image.save(O/'viewer_fit_demo.png')
zoom=image.resize((3840,2160),Image.Resampling.LANCZOS).crop((960,540,2880,1620));zoom.save(O/'viewer_zoom_demo.png');pair(image,zoom,'compare_viewer_zoom.jpg',['适屏 · 1×','放大 · 2×'], '使用 PC 标题背景演示几何效果（不是剧情 CG 或真机截图）。')
# Animation sample from two actual title backgrounds, as an explicit illustration.
other=art('title_bg2').convert('RGB');mid=Image.blend(image,other,.5);pair(image,mid,'compare_viewer_fade.jpg',['切换前 · 原始画面','切换途中 · 50%'], '原版标题背景演示交叉渐变；不代表实际剧情 CG 切换截图。')
