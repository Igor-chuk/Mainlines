"""Draw the real route/AI measurements from the shipping library; this is not a GPU framebuffer."""
from pathlib import Path
import math, ctypes,sys, json
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
q=ctypes.CDLL(str(root/'game/bin/libmainlines.so')).cage_evaluate;q.restype=ctypes.c_int64;q.argtypes=[ctypes.c_int64,ctypes.c_int64]
def f(op,arg=0):return q(op,arg)
f(230,1);length=f(14)*.001
def xy(s,side=0):return tuple(f(op,(round(s*1000)<<1)|side)*.001 for op in (10,12))
pts=[xy(length*j/640) for j in range(641)];x,z=zip(*pts);w,h=1400,850
img=Image.new('RGB',(w,h),'#14252c');draw=ImageDraw.Draw(img)
fontdir=Path('/usr/share/fonts/truetype/dejavu')
def tx(where,t,size=24,color='#e3ece4',bold=False):
 draw.text(where,t,font=ImageFont.truetype(str(fontdir/('DejaVuSans-Bold.ttf' if bold else 'DejaVuSans.ttf')),size),fill=color)
def pt(v):
 sc=min(690/(max(x)-min(x)),440/(max(z)-min(z)))
 return (415+(v[0]-(max(x)+min(x))*.5)*sc,444+(v[1]-(max(z)+min(z))*.5)*sc)
def dot(p,r,col):draw.ellipse([p[0]-r,p[1]-r,p[0]+r,p[1]+r],fill=col)
tx((46,30),'MAINLINES   /   СЛУЖБА ДВИЖЕНИЯ',16,'#a8c6ba',True);tx((44,66),'Москва: один круг в симуляции',42,bold=True)
tx((46,129),'Траектория, загрузка и остановки из нативного симулятора 0.3.0',20,'#b3c5bf')
draw.rounded_rectangle((36,190,796,738),radius=15,fill='#1d3239')
draw.line([pt(v) for v in pts],fill='#7bb6a5',width=4)
stnames=['Стрешнево','Ростокино','Угрешская'];colors=['#86cce1','#f5a67c','#e1b658']
for i,n in enumerate(stnames):
 p=pt(xy(f(15,i)*.001));dot(p,7,'#f8eaca');tx((p[0]+10,p[1]-24),n,17)
measure=[]
for i in range(120):
 f(1,600);measure.append((f(20)/3600,f(102,0)*.0036))
 if i==31:snapshot=[(f(100,j)*.001,f(110,j))for j in range(3)]
for i,(s,side) in enumerate(snapshot):
 p=pt(xy(s,side));dot(p,6,colors[i]);tx((p[0]-10,p[1]+5),'%d'%(i+1),14,colors[i],True)
tx((55,702),'Точки 1–3: позиции трёх составов, t = 5:20',16,'#abc3bb')
tx((836,190),'8,81 км',42,'#e3bc76',True);tx((838,247),'сжатое городское кольцо',21)
tx((838,311),'После 20 минут ИИ-рейса',24,bold=True)
for i in range(3):
 tx((838,369+i*36),f"{i+1}   {'2ТЭ25КМ' if i==1 else 'ЭС2Г'}     {f(114,i)*.000001:.2f} км    ·    {f(109,i)} остан.",20,colors[i])
tx((838,509),'Скорость первой ЭС2Г, км/ч',17,'#b6cbc1')
gx,gy,gw,gh=840,651,470,113
for y in [0,30,60]:draw.line((gx,gy-y/90*gh,gx+gw,gy-y/90*gh),fill='#345057',width=1)
draw.line([(gx+t/20*gw,gy-v/90*gh) for t,v in measure],fill=colors[0],width=3)
tx((838,674),f'Завершили поездку: {f(220)} пассажиров',19)
draw.line((42,760,1358,760),fill='#3a5158')
tx((45,785),'Схема по координатам игровой физики. Не скриншот и не замер FPS на Arc A770.',18,'#b5c5c1')
out=Path(sys.argv[1] if len(sys.argv)>1 else root/'out/Mainlines-0.3.0-Moscow.png');out.parent.mkdir(exist_ok=True,parents=True);img.save(out)
print(json.dumps(dict(output=str(out),route_m=length,sim_min=f(20)/3600,arrivals=f(220),served=[f(109,j)for j in range(3)],misses=[f(116,j)for j in range(3)],conflicts=f(24),collisions=f(37))))
