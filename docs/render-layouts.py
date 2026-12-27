from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
font='/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc'
def f(n): return ImageFont.truetype(font,n)
out=Path(__file__).parent
for mode in ['standard','split','floating','t9']:
 im=Image.new('RGB',(1600,620),'#dce5f1');d=ImageDraw.Draw(im)
 d.rounded_rectangle((8,8,1592,612),28,fill='#e8edf5',outline='#c1ccda',width=2)
 d.text((32,17),{'standard':'标准 26 键','split':'分离 26 键','floating':'悬浮 26 键','t9':'九键拼音'}[mode]+'   ▾     ☺     ✎',font=f(24),fill='#185ca7')
 d.text((1280,17),'锁定   设置   睡眠   ▾',font=f(23),fill='#304663')
 def row(labels,x,y,width,h=75):
  n=len(labels);w=width/n
  for i,k in enumerate(labels):
   a=x+i*w
   d.rounded_rectangle((int(a+3),y,int(a+w-3),y+h),11,fill='#fbfcfe',outline='#b8c6d7',width=2)
   d.text((a+w/2,y+h/2),k,font=f(22 if len(k)<5 else 17),fill='#24354b',anchor='mm')
 if mode=='split':
  for i,(l,r) in enumerate([('QWERT','YUIOP'),('ASDFG','HJKL'),('ZXCV','BNM')]):
   row(list(l),20,175+i*88,420);row(list(r),1160,175+i*88,420)
  d.rounded_rectangle((460,145,1140,515),20,fill='#d6e1ef',outline='#b5c6db',width=2)
  d.text((800,330),'触摸板',font=f(30),fill='#57708e',anchor='mm')
 elif mode=='t9':
  d.text((40,80),'haibucuo     还不错    海部    还    海',font=f(30),fill='#2461a2')
  for i,ls in enumerate([['分词','ABC','DEF','删除'],['GHI','JKL','MNO','重输'],['PQRS','TUV','WXYZ','0']]):
   row(ls,200,140+i*100,1200,88)
 else:
  for i,ls in enumerate([['esc']+[f'F{k}' for k in range(1,13)],list('~1234567890-=')+['删除'],['Tab']+list('QWERTYUIOP[]'),['⇪']+list('ASDFGHJKL'),['⇧']+list('ZXCVBNM')+['↵']]):
   row(ls,20,75+i*86,1560)
 row(['🌐','fn','⌃ control','⌥ option','⌘ command','符号','空格','中/英','←','→'],20,515,1560,75)
 im.save(out/(mode+'-v02.png'))
