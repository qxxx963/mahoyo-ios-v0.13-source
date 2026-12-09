from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import sys
out=Path(sys.argv[1]); root=Path(sys.argv[2]); assets=Path(sys.argv[3]);out.mkdir(parents=True,exist_ok=True)
font=lambda n:ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc',n,index=2)
panel=Image.open(assets/'dialog_win.cbg.png').convert('RGBA');btn=Image.open(assets/'dialog_btn_zc.cbg.png').convert('RGBA')
# Previews use previous stage artwork compositions, not live gameplay captures. The old overlay is schematic.
cases=[('overwrite','覆盖存档','是否覆盖？', 'v033_stage2/save_page1_slot13.png',True,'保存确认',['确认保存／覆盖','取消']),('load','读取存档','是否读档？','v033_stage2/load_page6_slot120.png',False,None,[]),('bookmark_save','添加书签','添加书签吗？','v032_real_previews/02_system_menu_sample_background.png',True,'添加书签',['添加书签','取消']),('bookmark_load','读取书签','是否快速读档？','v033_stage2/load_page6_slot120.png',True,None,[]),('title','返回标题','是否返回标题界面？','v032_real_previews/02_system_menu_sample_background.png',False,'返回标题画面？',['返回标题','继续游戏']),('reset','恢复文本初始设置','将文本设置恢复为初始设置','v033_stage8/settings_text.png',True,None,[]),('history','历史记录回溯','是否快速跳过？','v033_stage12/history_build343.png',True,None,[])]
for key,label,msg,path,default_no,oldtitle,oldbuttons in cases:
 base=Image.open(root/path).convert('RGBA').resize((1920,1080));
 if key in ('overwrite','load'):
  # Demonstration occupied slot: original-art city crop, not a historical save.
  cell=12 if key=='overwrite' else 19;x=210+305*(cell%5);y=50+180*(cell//5);sample=Image.open(root/'v032_real_previews/02_system_menu_sample_background.png').convert('RGBA').crop((0,0,1120,630)).resize((248,140));base.alpha_composite(sample,(x+15,y+32));draw=ImageDraw.Draw(base);draw.rectangle((255,809,1340,950),fill='#143544');draw.text((280,827),f'{13 if key=="overwrite" else 120}  ·  示例存档',font=font(30),fill='white');draw.text((280,880),'示例缩略图（非实际历史存档）',font=font(25),fill='white');
 new=base.copy();new.alpha_composite(panel,(496,round(139.79259*1080/448)));d=ImageDraw.Draw(new);d.text((960,round(177.79259*1080/448+50)),msg,font=font(32),anchor='mm',fill='white');y=round(229.92941*1080/448)
 for yes,x in [(True,990),(False,756)]:
  state=int(yes!=default_no);sy=0 if yes else 64;new.alpha_composite(btn.crop((172*state,sy,172*(state+1),sy+64)),(x,y))
 new.convert('RGB').save(out/f'{key}_build345.png')
 old=base.copy();d=ImageDraw.Draw(old)
 if oldtitle:
  old=Image.alpha_composite(old,Image.new('RGBA',old.size,(6,13,22,180)));d=ImageDraw.Draw(old);d.text((960,160),oldtitle,font=font(56),anchor='mm',fill='white');
  for i,txt in enumerate(oldbuttons):
   rect=(510,390+i*170,1410,510+i*170) if key=='bookmark_save' else (350,420+i*190,1570,550+i*190)
   d.rectangle(rect,fill='#253143',outline='#85785e',width=2);d.text(((rect[0]+rect[2])/2,(rect[1]+rect[3])/2),txt,font=font(38),anchor='mm',fill='#ddd6c3')
 if key=='history':old=Image.open(root/'v033_stage13/history_confirm_build344.png').convert('RGBA')
 c=Image.new('RGB',(1920,630),'#14212b');dr=ImageDraw.Draw(c);dr.text((20,8),f'Build 344 · {label}'+('（旧布局示意）' if oldtitle else '（旧预览）'),font=font(26),fill='white');dr.text((980,8),f'Build 345 · {label}（原版贴图合成）',font=font(26),fill='white');c.paste(old.convert('RGB').resize((960,540),Image.Resampling.LANCZOS),(0,47));c.paste(new.convert('RGB').resize((960,540),Image.Resampling.LANCZOS),(960,47));dr.text((20,597),'静态预览，非真机截图；底层界面沿用历史合成图，弹窗坐标参考 Switch 逆向，使用 PC 原版资源。',font=font(22),fill='#c9dbe2');c.save(out/f'compare_{key}_dialog.jpg',quality=92)
# Gallery of 6 new flows at 960x540 each
selected=cases[:6]; c=Image.new('RGB',(1920,3*586),'#14212b');dr=ImageDraw.Draw(c)
for i,(key,label,*_) in enumerate(selected):
 x=i%2*960;y=i//2*586;dr.text((x+15,y+6),label,font=font(26),fill='white');c.paste(Image.open(out/f'{key}_build345.png').resize((960,540),Image.Resampling.LANCZOS),(x,y+40))
c.save(out/'dialog_overview.jpg',quality=92)
