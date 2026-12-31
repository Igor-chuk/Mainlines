#!/usr/bin/env python3
"""Original fictional simulator LCD graphics; not based on the real vehicle control software."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import math
root=Path(__file__).resolve().parents[1]/'game/assets/cab'
F='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';B='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def font(n,b=False):return ImageFont.truetype(B if b else F,n)
BG=(13,20,25);TOP=(22,36,43);INK=(185,213,215);CYAN=(113,169,167);GRAY=(102,132,137);LINES=(40,66,72)
def start(w,h,name,sub):
 im=Image.new('RGB',(w,h),BG);d=ImageDraw.Draw(im)
 d.rounded_rectangle((7,7,w-7,h-7),radius=15,fill=BG,outline=(54,80,84),width=3)
 d.rectangle((15,18,w-15,74),fill=TOP);d.text((28,27),name,font=font(25,True),fill=INK)
 d.text((w-28,32),sub,font=font(19),fill=CYAN,anchor='ra')
 return im,d
def text(d,xy,t,n=23,b=False,fill=INK,anchor=None):d.text(xy,t,font=font(n,b),fill=fill,anchor=anchor)
def panel(d,box,title):
 d.rounded_rectangle(box,radius=10,fill=(16,28,34),outline=LINES,width=2);text(d,(box[0]+15,box[1]+13),title,21,True,CYAN)
def line(d,xy,col=LINES,w=2):d.line(xy,fill=col,width=w)
def save(im,n):im.save(root/(n+'_10.webp'),quality=92,method=6)
# Genuine live speed digits are scene geometry. The center is reserved for
# their existing immutable game-state readout: no simulated fake numbers.
im,d=start(1024,512,'MAINLINES / ПРИБОРЫ','ИГРОВАЯ СИМУЛЯЦИЯ')
panel(d,(30,91,224,448),'СЦЕНАРИЙ');panel(d,(800,91,994,448),'РЕЙС')
for y,k,v in [(154,'Модель','ЭГЭ2Тв 3.0'),(235,'Дисплей','Скорость'),(316,'Режим','Игровой')]:
 text(d,(48,y),k,20,False,GRAY);text(d,(48,y+31),v,21,True,INK)
for y,k,v in [(154,'Формат','Цифровой'),(235,'Единицы','км/ч'),(316,'Интерфейс','ML View')]:
 text(d,(817,y),k,20,False,GRAY);text(d,(817,y+31),v,21,True,INK)
c=(512,260);r=213
for i in range(41):
 t=math.radians(155+230*i/40);out=(c[0]+r*math.cos(t),c[1]+r*math.sin(t));rr=r-(25 if i%5==0 else 13);inn=(c[0]+rr*math.cos(t),c[1]+rr*math.sin(t));line(d,(out,inn),CYAN if i%5==0 else (66,103,109),5 if i%5==0 else 2)
 if i%10==0:
  xy=(c[0]+(r-52)*math.cos(t),c[1]+(r-52)*math.sin(t));text(d,xy,str(i*4),20,False,GRAY,'mm')
text(d,(512,369),'км/ч',25,False,GRAY,'mm');text(d,(512,458),'СВОЯ ЖЕЛЕЗНАЯ ДОРОГА',19,True,CYAN,'mm')
save(im,'speed')
im,d=start(1024,512,'MAINLINES / СОСТАВ','ИГРОВОЙ РЕЖИМ')
panel(d,(32,86,992,278),'ЭГЭ2Тв 3.0 • ИГРОВАЯ КОМПОНОВКА')
for i in range(6):
 x=65+i*152;box=(x,158,x+133,231);d.rounded_rectangle(box,radius=13,fill=(36,57,65),outline=(117,155,157),width=3)
 d.rectangle((x+10,170,x+122,182),fill=(137,71,63));d.rectangle((x+10,190,x+122,214),fill=(79,106,108))
 for j in range(4):d.rounded_rectangle((x+17+j*26,194,x+36+j*26,209),radius=4,fill=(13,31,37))
 text(d,(x+66,247),str(i+1),18,True,GRAY,'mm')
panel(d,(32,295,475,480),'СЕРВИС');panel(d,(492,295,992,480),'МОДЕЛЬ РЕЙСА')
for y,k,v in [(360,'СОСТАВ','6 игровых вагонов'),(418,'ТЕМА','MAINLINES')]:
 text(d,(50,y),k,20,False,GRAY);text(d,(455,y),v,23,True,INK,'ra')
for y,k,v in [(360,'МАРШРУТ','ВЫМЫШЛЕННЫЙ'),(418,'ТЕЛЕМЕТРИЯ','SIM / VIEW')]:
 text(d,(510,y),k,20,False,GRAY);text(d,(970,y),v,22,True,INK,'ra')
save(im,'formation')
im,d=start(640,512,'MAINLINES','SIM')
panel(d,(26,95,614,448),'ИНФОРМАЦИЯ')
for y,k,v in [(160,'МОДЕЛЬ','Иволга 3.0'),(233,'ЭКРАН','Игровой'),(306,'СЦЕНА','Пассажирская')]:
 text(d,(47,y),k,21,False,GRAY);text(d,(591,y),v,28,True,INK,'ra');line(d,(47,y+51,592,y+51))
text(d,(320,472),'РАЗРАБОТКА / MAINLINES',19,True,CYAN,'mm')
save(im,'side')
