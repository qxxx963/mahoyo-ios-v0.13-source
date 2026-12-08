from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import struct,shutil
P=Path('/mnt/data/v033_stage10'); O=Path('/mnt/data/v033_stage11'); R=Path('/mnt/data/research_v033/rgba')
font=lambda n:ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',n)
b=(R/'cg_cursol.cbg.rgba').read_bytes(); cursor=Image.frombytes('RGBA',struct.unpack('<II',b[:8]),b[8:]); assert cursor.size==(336,189)
for page in (1,21):
 old=Image.open(P/f'gallery_page_{page}.png').convert('RGBA'); new=old.copy(); new.alpha_composite(cursor,(54,174)); new.convert('RGB').save(O/f'gallery_page_{page}_focus.png')
 im=Image.new('RGB',(1920,650),'#101d28'); d=ImageDraw.Draw(im)
 d.text((18,8),f'Build 341 · 第{page}页（未解锁格无光标）',font=font(27),fill='white')
 d.text((978,8),f'Build 342 · 第{page}页（原版光标贴图）',font=font(27),fill='white')
 for i,img in enumerate((old,new)):im.paste(img.convert('RGB').resize((960,540),Image.Resampling.LANCZOS),(i*960,50))
 d.text((20,606),'真实 HFA 静态合成；光标允许停在未解锁格（knife 行为参考），PC 光标偏移及动画未确认。',font=font(24),fill='#c9dbe2')
 im.save(O/f'compare_gallery_focus_{page}.jpg',quality=94)
for f in ['compare_title.jpg','compare_save.jpg','compare_music.jpg','compare_text.jpg','compare_audio.jpg','compare_voice.jpg','settings_manual.png','compare_gallery_1.jpg','compare_gallery_21.jpg','native_cg_evidence.jpg']:
 shutil.copy2(P/f,O/f)
cursor.save(O/'cg_cursor_original.png')
