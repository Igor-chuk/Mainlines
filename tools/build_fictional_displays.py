#!/usr/bin/env python3
"""Original fictional simulator screen graphics. Do not copy real
railway safety interfaces. Live speed remains actual game state mesh."""
from PIL import Image,ImageDraw,ImageFont
import pathlib,sys
out=pathlib.Path(sys.argv[1]);out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
def F(n):return ImageFont.truetype(font,n)
def canvas():
 im=Image.new('RGB',(1024,512),(17,26,29));d=ImageDraw.Draw(im)
 d.rounded_rectangle((14,14,1009,497),radius=20,outline=(79,102,107),width=3)
 d.rectangle((25,25,999,73),fill=(34,55,61))
 d.text((43,35),'MAINLINES',font=F(25),fill=(186,211,213))
 d.text((807,39),'SIM / LIVE',font=F(21),fill=(119,174,175))
 return im,d
def text(d,xy,s,size=22,col=(159,183,181)):d.text(xy,s,font=F(size),fill=col)
def line(d,xy,c=(66,101,96),width=2):d.line(xy,fill=c,width=width)
im,d=canvas()
text(d,(46,91),'ПОЕЗД  /  СОСТАВ',22)
for j in range(6):
 x=52+j*152
 d.rounded_rectangle((x,135,x+125,200),radius=9,fill=(32,60,65),outline=(101,148,150),width=2)
 d.rounded_rectangle((x+15,149,x+110,169),radius=4,outline=(78,139,145),width=2)
 d.ellipse((x+20,186,x+30,196),fill=(144,173,170));d.ellipse((x+97,186,x+107,196),fill=(144,173,170))
 text(d,(x+50,169),str(j+1),17)
text(d,(46,252),'САЛОН',20)
text(d,(46,288),'Температура',20);text(d,(46,330),'Пассажиры',20);text(d,(46,373),'Освещение',20)
for y,n in [(299,.64),(341,.43),(383,.82)]:
 d.rounded_rectangle((240,y,490,y+19),radius=6,fill=(39,61,65))
 d.rounded_rectangle((240,y,240+int(250*n),y+19),radius=6,fill=(87,142,137))
text(d,(560,252),'МАРШРУТ',20)
line(d,[(581,310),(675,310),(753,361),(864,361),(947,310)],(102,169,174),5)
for x,y in [(581,310),(675,310),(753,361),(864,361),(947,310)]:
 d.ellipse((x-8,y-8,x+8,y+8),fill=(146,202,199),outline=(17,30,34),width=2)
text(d,(49,455),'Интерфейс симулятора',18,(110,148,150))
im.save(out/'formation.webp','WEBP',quality=92,method=6)
im,d=canvas()
text(d,(45,92),'СКОРОСТЬ',22)
# Retain a blank center for the actual geometry-driven live speed digits.
for i in range(23):
 import math
 a=math.pi*(.05+.9*i/22);cx=512;cy=303;r=155
 p=(cx+math.cos(a)*r,cy-math.sin(a)*r);q=(cx+math.cos(a)*(r+14 if i%5==0 else r+7),cy-math.sin(a)*(r+14 if i%5==0 else r+7))
 line(d,[p,q],(129,185,182),3 if i%5==0 else 2)
for i,n in enumerate([0,40,80,120,160]):
 import math
 a=math.pi*(.95-.9*i/4);x=512+math.cos(a)*190;y=302-math.sin(a)*190
 text(d,(x-15,y-11),str(n),19)
text(d,(478,351),'км/ч',22)
d.rounded_rectangle((52,379,972,453),radius=10,fill=(25,47,51),outline=(60,95,101),width=2)
text(d,(75,401),'СЦЕНАРИЙ  /  СВОБОДНЫЙ РЕЙС',22)
im.save(out/'speed.webp','WEBP',quality=92,method=6)
im,d=canvas()
text(d,(50,92),'ПОЕЗДКА',25)
for j,(name,desc) in enumerate([('Режим','Свободный рейс'),('Погода','Световой профиль'),('Состав','Пассажирский')]):
 y=157+j*97
 d.rounded_rectangle((50,y,974,y+76),radius=12,fill=(29,48,53),outline=(59,87,89),width=2)
 text(d,(79,y+12),name,23);text(d,(392,y+12),desc,24,(155,211,202))
im.save(out/'side.webp','WEBP',quality=92,method=6)
