from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import sys
O=Path(sys.argv[1]); A=Path(sys.argv[2]); B=Path(sys.argv[3]);
def font(n):return ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSerifCJK-Regular.ttc',n,index=2)
def put(im,art,xy):im.alpha_composite(art,tuple(map(round,xy)))
base=Image.open(B).convert('RGBA');panel=Image.open(A/'dialog_win.cbg.png').convert('RGBA');buttons=Image.open(A/'dialog_btn_zc.cbg.png').convert('RGBA')
new=base.copy();put(new,panel,(496,139.79259*1080/448));d=ImageDraw.Draw(new);d.text((960,177.79259*1080/448+50),'是否快速跳过？',font=font(32),anchor='mm',fill='white');put(new,buttons.crop((0,0,172,64)),(990,229.92941*1080/448));put(new,buttons.crop((172,64,344,128)),(756,229.92941*1080/448));new.convert('RGB').save(O/'history_confirm_build344.png')
# A schematic of the previous system alert, not an iOS screenshot.
old=Image.alpha_composite(base,Image.new('RGBA',base.size,(0,0,0,95)));d=ImageDraw.Draw(old);d.rounded_rectangle((570,305,1350,775),radius=36,fill='#f2f2f7');d.text((960,380),'回到这段剧情？',font=font(40),anchor='mm',fill='#15151a');d.multiline_text((960,490),'将尝试从原始剧情重建状态；\n无法重建时会保留当前进度。\n建议先存档。',font=font(28),anchor='mm',align='center',fill='#27272c',spacing=9);d.line((570,650,1350,650),fill='#cacace',width=2);d.line((960,650,960,775),fill='#cacace',width=2);d.text((765,711),'取消',font=font(34),anchor='mm',fill='#007aff');d.text((1155,711),'回到此处',font=font(34),anchor='mm',fill='#e33838');old.convert('RGB').save(O/'history_confirm_build343_illustration.png')
canvas=Image.new('RGB',(1920,654),'#14212b');d=ImageDraw.Draw(canvas)
for i,(im,label) in enumerate([(old,'Build 343 · 旧系统弹窗示意'),(new,'Build 344 · 原版贴图合成')]):
 d.text((20+i*960,9),label,font=font(27),fill='white');canvas.paste(im.convert('RGB').resize((960,540),Image.Resampling.LANCZOS),(960*i,50))
d.text((20,606),'两侧均为静态示意，非真机截图；新布局为 Switch 逆向坐标参考，使用 PC 资源及原版提示文字。',font=font(24),fill='#c9dbe2');canvas.save(O/'compare_history_confirm.jpg',quality=94)
art=Image.new('RGBA',(1200,630),'#14212b');d=ImageDraw.Draw(art);d.text((25,15),'PC 原版确认框与四语言按钮素材（简体中文示例）',font=font(26),fill='white');put(art,panel,(136,55));put(art,buttons,(342,430));art.convert('RGB').save(O/'native_dialog_assets.jpg',quality=95)
