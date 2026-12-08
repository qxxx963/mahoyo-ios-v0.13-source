from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import sys
out=Path(sys.argv[1]); data=Path(__file__).with_name('preview-read-fade.tsv')
F='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'; S='/usr/share/fonts/truetype/arphic-gbsn00lp/gbsn00lp.ttf'
def font(n):return ImageFont.truetype(F,n,index=2)
img=Image.new('RGB',(1600,1090),'#111a22');d=ImageDraw.Draw(img)
d.text((50,28),'已读正文淡化 · Build 355 / 356',font=font(43),fill='#edf4f7')
d.text((50,94),'相同的已读段落与下一段文字 · 只比较已读文字透明度',font=font(25),fill='#a5b9c8')
d.text((240,152),'旧版：直接变暗',font=font(29),fill='#ccd8e0')
d.text((925,152),'新版：500 ms 渐暗',font=font(29),fill='#80d4e6')
for idx,line in enumerate(data.read_text().splitlines()):
    ms,alpha=map(int,line.split('\t'));y=210+idx*155
    d.text((48,y+49),f'{ms:3} ms',font=font(27),fill='#bacbd5')
    for col,a in [(0,round(.45*255)),(1,alpha)]:
        x=210+col*680;d.rounded_rectangle((x,y,x+640,y+135),radius=10,fill='#26343f',outline='#415b6a',width=2)
        layer=Image.new('RGBA',img.size);ld=ImageDraw.Draw(layer)
        ld.text((x+28,y+18),'窗外的灯光渐渐亮了起来。',font=ImageFont.truetype(S,39),fill=(244,247,251,a),stroke_width=1,stroke_fill=(0,0,0,a))
        ld.text((x+28,y+77),'夜色中，风声依旧。',font=ImageFont.truetype(S,39),fill=(244,247,251,255),stroke_width=1,stroke_fill=(0,0,0,255))
        img=Image.alpha_composite(img.convert('RGBA'),layer).convert('RGB');d=ImageDraw.Draw(img)
        d.text((x+500,y+81),f'{a/255:.0%}',font=font(27),fill='#a5d3df')
d.text((50,1018),'示意：使用实际 C++ 渐暗数值与虚构中文句子；新段文字固定可见，以隔离已读文字变化。',font=font(23),fill='#a5b9c8')
d.text((50,1051),'Linux 字体静态合成，并非 Steam 或 iPhone 实机截图。',font=font(21),fill='#a5b9c8')
img.save(out/'compare_read_fade.jpg',quality=94,subsampling=0)
