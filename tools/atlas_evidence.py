"""Render per-line proof from native coordinates and recorded FreeCager game journeys. Not a game screenshot."""
from pathlib import Path
import math, ctypes, json, sys
from PIL import Image, ImageDraw, ImageFont
root=Path(__file__).resolve().parents[1]
src=Path(sys.argv[1]);dst=Path(sys.argv[2])
cat=json.loads((root/'game/data/atlas.json').read_text())
core=ctypes.CDLL(str(root/'game/bin/libmainlines.so')).cage_evaluate
core.argtypes=[ctypes.c_int64,ctypes.c_int64];core.restype=ctypes.c_int64
def q(op,n=0):return core(op,n)
def trip(k):
 file=src/('game-'+str(k)+('-free' if k in (2,6) else '')+'.log')
 return json.loads(next(t for t in file.read_text().splitlines() if t.startswith('MAINLINES_ATLAS_TRIP ')).split(' ',1)[1])
img=Image.new('RGB',(1400,950),'#12272e');d=ImageDraw.Draw(img)
fontdir=Path('/usr/share/fonts/truetype/dejavu')
def tx(x,y,s,px=20,color='#dfeee9',b=False):
 f=ImageFont.truetype(str(fontdir/('DejaVuSans-Bold.ttf' if b else 'DejaVuSans.ttf')),px);d.text((x,y),s,font=f,fill=color)
colors=['#73bcd5','#e7bb72','#7fc398','#ed997e']
tx(48,31,'M A I N L I N E S    /    0 . 3 . 1',20,'#a5c9bd',True);tx(43,65,'Четыре страны в игровом атласе',48,b=True)
tx(48,135,'Семь фактически проеханных участков  •  Реальная геометрия игры, не масштаба местности',22,'#bbd0c8')
for slot,k in enumerate([2,3,4,5,6,7,8]):
 r=trip(k);route=cat['lines'][k-2];q(230,k|(256 if r['adapter'] else 0))
 ox=36+(slot%4)*336;oy=208+(slot//4)*322;d.rounded_rectangle((ox,oy,ox+318,oy+300),radius=15,fill='#1d363d')
 c=colors[route['region']];origin=cat['cities'][route['cities'][0]]['local'];end=r['terminal']
 tx(ox+15,oy+14,f'{origin} → {end}',18,c,True)
 m=q(14)*.001;st=q(15,0)*.001;fin=q(15,len(route['cities'])-1)*.001
 def pt(s):return [q(o,round(s*1000)*2)*.001 for o in (10,12)]
 pts=[pt(st+(fin-st)*i/240) for i in range(241)]
 xx,zz=zip(*pts);sc=min(263/max(1,max(xx)-min(xx)),105/max(1,max(zz)-min(zz)))
 def scr(p):return (ox+159+(p[0]-(min(xx)+max(xx))*.5)*sc,oy+113+(p[1]-(min(zz)+max(zz))*.5)*sc)
 d.line([scr(p)for p in pts],fill=c,width=3)
 for i in range(len(route['cities'])):
  x,y=scr(pt(q(15,i)*.001));d.ellipse((x-4,y-4,x+4,y+4),fill='#f4ead3')
 train='2ТЭ25КМ' if r['stock']=='diesel' else 'ЭС2Г';sec=round(r['sim_s'])
 tx(ox+16,oy+181,f"{r['distance_m']/1000:.2f} км    /    {sec//60}:{sec%60:02d}",24,b=True)
 tx(ox+16,oy+223,f"{train}   •   {r['gauge']} мм",19)
 tx(ox+16,oy+257,'Песочница: адаптер' if r['adapter'] else 'Строгий допуск',17,c)
ox=36+3*336;oy=208+322
tx(ox+8,oy+24,'Брэст: пересадка',23,b=True);tx(ox+9,oy+78,'1435 → 1520 мм',26,colors[1],True)
tx(ox+9,oy+130,'После выхода из вагона',17);tx(ox+9,oy+158,'переход на платформу',17);tx(ox+9,oy+186,'другого участка в 07:45.',17)
d.line((42,863,1350,863),fill='#496067');tx(45,881,'Дистанции и время взяты из headless-прогона FreeCager. Это схема, не кадр Vulkan и не тест FPS.',19,'#abc3bb')
dst.parent.mkdir(parents=True,exist_ok=True);img.save(dst)
