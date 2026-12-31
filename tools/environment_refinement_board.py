#!/usr/bin/env python3
"""Compare already exported exact-resident CPU diagnostics; never create fake game frames.
Run environment_board.py on each FreeCager review export first. Input layout:
render-{before,after}-{moscow,gdansk,minsk,lviv,irkutsk,vladivostok}-city
and render-{before,after}-{gdansk,minsk,irkutsk,vladivostok}-nature.
"""
import json,sys
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
source,out=map(Path,sys.argv[1:]);out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(s,weight=False):return ImageFont.truetype(bold if weight else font,s)
cities=[('moscow','Россия · Москва'),('gdansk','Польша · Гданьск'),('minsk','Беларусь · Минск'),('lviv','Украина · Львов'),('irkutsk','Россия · Иркутск'),('vladivostok','Россия · Владивосток')]
W=1880;cellw=910;cellh=512;top=126;row=556;pad=22
def verified_image(v,k,mode,frame):
 d=source/f'render-{v}-{k}-{mode}';m=json.loads((d/'manifest.json').read_text())
 assert m['version'].startswith('0.5.0' if v=='before' else '0.5.1'),m
 assert m['source']=='exact resident mesh and transforms; CPU diagnostic',m
 return Image.open(d/f'{frame}.png').convert('RGB').resize((cellw,cellh),Image.Resampling.LANCZOS)
def board(name,title,pairs):
 im=Image.new('RGB',(W,top+row*len(pairs)+56),(16,28,37));d=ImageDraw.Draw(im)
 d.text((pad,14),'MAINLINES  /  0.5.1',font=F(40,True),fill=(234,239,236))
 d.text((pad,69),title,font=F(27,True),fill=(227,207,151))
 d.text((pad,103),'0.5.0 · до',font=F(21,True),fill=(182,194,201));d.text((W//2+5,103),'0.5.1 · после',font=F(21,True),fill=(181,220,207))
 for j,(tag,label,mode,frame) in enumerate(pairs):
  y=top+j*row
  d.text((pad,y+3),label,font=F(23,True),fill=(230,220,192))
  for col,v in enumerate(['before','after']):
   x=pad+col*(cellw+15)
   im.paste(verified_image(v,tag,mode,frame),(x,y+34))
 d.text((pad,im.height-42),'Одинаковые камеры · точные меши FreeCager · CPU-проекция, не GPU-скриншоты · PBR и новый свет не начаты',font=F(19),fill=(170,187,190))
 im.save(out/f'Mainlines-0.5.1-{name}.jpg',quality=92,optimize=True,subsampling=0)
board('cities','УЗНАВАЕМОСТЬ ГОРОДОВ · ПАНОРАМЫ',[(k,l,'city','panorama') for k,l in cities])
board('streets','ГЕОМЕТРИЯ УЛИЦ · УРОВЕНЬ ГЛАЗ',[(k,l,'city','civic') for k,l in cities])
board('approaches','ПОДХОДЫ К ВОКЗАЛАМ · ВЫСОТА ВОДИТЕЛЯ',[(k,l,'city','approach') for k,l in cities])
board('stations','ВОКЗАЛЫ И ПЛАТФОРМЫ · РАЗНЫЕ СИЛУЭТЫ',[(k,l,'city','station') for k,l in cities])
board('nature','РЕЛЬЕФ, ЛЕС И ВОДА · РЕАЛЬНАЯ ГЕОМЕТРИЯ',[(k,l,'nature','landscape') for k,l in cities if k in ['gdansk','minsk','irkutsk','vladivostok']]+[('irkutsk','Иркутск · береговая долина','city','waterfront'),('vladivostok','Владивосток · вымышленная морская панорама','city','waterfront')])
