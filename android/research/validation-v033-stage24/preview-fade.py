from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
out=Path('/mnt/data/v033_stage24')
F='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'; S='/usr/share/fonts/truetype/arphic-gbsn00lp/gbsn00lp.ttf'
def font(n):return ImageFont.truetype(F,n,index=2)
img=Image.new('RGB',(1500,960),'#111a22');d=ImageDraw.Draw(img)
d.text((55,35),'正文逐字淡入 · Build 354 / 355',font=font(42),fill='#edf4f7')
d.text((55,99),'同一文本、同一时间点 · 测试速度 10 字/秒 · 人工示例文字',font=font(23),fill='#9fb2bf')
d.text((260,163),'旧版 · 整字跳现',font=font(30),fill='#c5d1d8')
d.text((915,163),'新版 · 按进度淡入',font=font(30),fill='#80d4e6')
frames=[]
for line in Path('/tmp/s24_preview.tsv').read_text().splitlines():
    a=line.split('\t')
    if a[0]=='F':frames.append((list(map(int,a[1:])),[]))
    else:frames[-1][1].append((a[1],float(a[2]),float(a[3]),int(a[4]),int(a[5])))
for (ms,modern,visible,alpha),glyphs in frames:
    row=[225,250,275,300].index(ms); x=225+modern*630; y=220+row*160
    if modern==0:d.text((55,y+38),f'{ms} ms',font=font(26),fill='#acbcc8')
    d.rounded_rectangle((x,y,x+600,y+138),radius=12,fill='#23313d',outline='#405766',width=2)
    overlay=Image.new('RGBA',img.size);od=ImageDraw.Draw(overlay)
    for text,gx,gy,a,ruby in glyphs:
        if a==0:continue
        f=ImageFont.truetype(S if not ruby else F,52 if not ruby else 23,index=0 if not ruby else 2)
        od.text((x+55+gx,y+10+gy),text,font=f,fill=(246,248,250,a),anchor='ls',stroke_width=1,stroke_fill=(0,0,0,a))
    img=Image.alpha_composite(img.convert('RGBA'),overlay).convert('RGB');d=ImageDraw.Draw(img)
    d.text((x+400,y+95),f'下一字 {alpha/255:.0%}',font=font(21),fill='#9eb7c5')
d.text((55,885),'示意图：真实 C++ 进度与布局计算；Linux 字体合成，不是 iPhone 或 PC 实机画面。',font=font(21),fill='#9fb2bf')
img.save(out/'compare_glyph_fade.jpg',quality=94,subsampling=0)
