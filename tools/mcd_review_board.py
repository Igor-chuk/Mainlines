#!/usr/bin/env python3
"""Generate labeled sheets from actual resident mesh exports and the playable atlas manifest.
No external photos or concept art are packaged. CPU diagnostics are not gameplay framebuffer images.
"""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import sys,json,math,textwrap
root=Path(__file__).resolve().parents[1]
raw=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(n,b=False):return ImageFont.truetype(bold if b else font,n)
BG='#142129';INK='#e5eeec';SUB='#a9bbb9';ACC='#8ed3c4'
def board(name,title,subtitle,items,cols=2):
 w,h=920,518;pad=23;g=17;header=109;foot=49;ch=39
 rows=math.ceil(len(items)/cols);W=cols*w+(cols-1)*g+2*pad;H=header+rows*(h+ch+g)+foot
 im=Image.new('RGB',(W,H),BG);d=ImageDraw.Draw(im)
 d.text((pad,12),title,font=F(39,True),fill=INK);d.text((pad,67),subtitle,font=F(20),fill=ACC)
 for i,(folder,file,title) in enumerate(items):
  p=raw/folder/'render'/(file+'.png');m=json.loads((p.parent/'manifest.json').read_text());assert m['source']=='exact resident mesh and transforms; CPU diagnostic',m
  img=Image.open(p).convert('RGB');assert img.size==(w,h),img.size
  x=pad+(i%cols)*(w+g);y=header+(i//cols)*(h+ch+g)
  d.text((x,y),title,font=F(23,True),fill=INK);im.paste(img,(x,y+ch))
 d.text((pad,H-40),'Точные меши и трансформы FreeCager · CPU-проекция для проверки геометрии, НЕ GPU-скриншот · материалы и свет следующего этапа не начаты.',font=F(18),fill=SUB)
 im.save(out/name,quality=94,optimize=True,subsampling=0)
def map_board():
 cat=json.loads((root/'game/data/atlas.json').read_text());lines=[r for r in cat['lines'] if r.get('diameter')];cities={i:c for i,c in enumerate(cat['cities'])};used={i for r in lines for i in r['cities']};links={i:[r['diameter'] for r in lines if i in r['cities']] for i in used}
 W=2000;H=1390;im=Image.new('RGB',(W,H),BG);d=ImageDraw.Draw(im);pad=43
 d.text((pad,17),'MAINLINES  /  МОСКОВСКИЕ ДИАМЕТРЫ',font=F(45,True),fill=INK)
 d.text((pad,85),'0.5.2 · четыре отдельных игровых мира · реальные названия, авторская сокращённая схема',font=F(23),fill=ACC)
 shared=[i for i in used if len(links[i])>1]
 for j,r in enumerate(lines):
  top=149+j*270;col=r['color'];name=r['name'];ns=r['cities'];n=len(ns);Y=top+143;left=96;right=W-96
  d.rounded_rectangle((pad,top,W-pad,top+245),radius=15,fill='#1d3239')
  d.rounded_rectangle((pad+15,top+13,pad+100,top+69),radius=12,fill=col)
  d.text((pad+31,top+24),f"D{r['diameter']}",font=F(25,True),fill='#142129')
  d.text((pad+118,top+17),name.split('·',1)[1].strip(),font=F(29,True),fill=INK)
  stat=f"{n} остановок  ·  {sum(r['legs_m'])/1000:.1f} км авторских перегонов";d.text((W-pad-20-d.textlength(stat,font=F(18)),top+28),stat,font=F(18),fill=SUB)
  pts=[(left+(right-left)*i/(n-1),Y) for i in range(n)];d.line(pts,fill=col,width=13)
  for i,node in enumerate(ns):
   x,y=pts[i];inter=len(links[node])>1;rad=12 if inter else 8
   d.ellipse((x-rad,y-rad,x+rad,y+rad),fill='#f4f4e4',outline=('#ffffff' if inter else col),width=3)
   if inter:d.ellipse((x-5,y-5,x+5,y+5),fill='#23383b')
   label=cities[node]['local'];parts=[]
   if len(label)>15:parts=textwrap.wrap(label,16,break_long_words=False,break_on_hyphens=True)
   else:parts=[label]
   yy=Y-46-(len(parts)-1)*19 if i%2==0 else Y+19
   for p in parts:
    bb=d.textbbox((0,0),p,font=F(18,True if inter else False));d.text((max(pad+3,min(W-pad-3-(bb[2]-bb[0]),x-(bb[2]-bb[0])/2)),yy),p,font=F(18,inter),fill=INK);yy+=20
   if inter:
    codes='/'.join('D'+str(k) for k in links[node]);d.text((x-29,(Y+19 if i%2==0 else Y-40)),codes,font=F(15,True),fill=col)
  d.text((pad+20,top+212),' • '.join(cities[i]['local'] for i in ns if len(links[i])>1) or 'Пересадки доступны через общие игровые хабы',font=F(17),fill=SUB)
 d.text((pad,H-153),'ПЕРЕСАДКИ  ·  выделенные узлы с обозначениями D1/D4, D2/D4 и D1/D3',font=F(20,True),fill=ACC)
 d.text((pad,H-112),'D2 ↔ московское кольцо: Стрешнево; Москва дальнего следования ↔ центральные городские вокзалы; переходы выполняются через F10.',font=F(20),fill=INK)
 d.text((pad,H-58),'Пассажирская структура взята из открытых материалов Московского транспорта. Расстояния, координаты, пути и интервалы авторские игровые, не операционная схема.',font=F(18),fill=SUB)
 im.save(out/'Mainlines-0.5.2-МЦД-схема.png',optimize=True)
if __name__=='__main__':
 map_board()
 if '--map-only' not in sys.argv:
  board('Mainlines-0.5.2-Москва.jpg','MAINLINES  /  МОСКВА 0.5.2','Конкретные городские силуэты в реально подгруженной сцене',[
   ('belorussky','landmark','D1/D4 · Белорусская / Тверская Застава'),('savelovsky','landmark','D1/D4 · Савёловская'),('three','landmark','D2/D4 · Площадь трёх вокзалов'),('kursky','landmark','D2/D4 · Курская'),('city','city_river','D1/D4 · Москва-Сити / условная Москва-река'),('city','landmark','D1/D4 · «Эволюция» / городской павильон'),('tsaritsyno','landmark','D2 · Царицыно'),('ostankino','landmark','D3 · Останкино')])
  board('Mainlines-0.5.2-Иволга.jpg','MAINLINES  /  ЭГЭ2Тв «ИВОЛГА 3.0»','Новый независимый шестивагонный состав · 138,8 м · реальные двери, колёсные пары и кабина в сцене',[
   ('ivolga','iv_nose','Передняя маска / боковая форма'),('ivolga','iv_front','Фронтальный ракурс'),('ivolga','iv_salon','Пассажирский салон / проход'),('ivolga','iv_cab','Игровая кабина / реальный спидометр'),('ivolga','iv_formation','Состав на платформе'),('ivolga','iv_door','Открытая дверь / посадочная зона')])
  board('Mainlines-0.5.2-Moscow-before-after.jpg','MAINLINES  /  МОСКВА: ДО И ПОСЛЕ','Одна и та же линия 5, станция Москва, идентичные камеры относительно пути · исходная 0.5.1 слева',[
   ('moscow-old','civic','0.5.1 · вид на район'),('moscow-new','civic','0.5.2 · вид на район'),('moscow-old','panorama','0.5.1 · панорама'),('moscow-new','panorama','0.5.2 · панорама')])
