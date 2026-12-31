#!/usr/bin/env python3
"""Original fictional game passenger-information texture, no real timetable data."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
r=Path(__file__).resolve().parents[1]
im=Image.new('RGB',(1024,480),(222,226,222));d=ImageDraw.Draw(im)
def f(n,heavy=False):return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans'+('-Bold' if heavy else '')+'.ttf',n)
d.rectangle((0,0,1024,105),fill=(34,58,66));d.text((36,22),'MAINLINES',font=f(48,True),fill=(243,245,236));d.text((988,35),'ПРИГОРОДНЫЕ РЕЙСЫ',font=f(24,True),fill=(228,232,218),anchor='ra')
d.rounded_rectangle((36,132,107,205),radius=15,fill=(229,170,54));d.text((71,167),'i',font=f(52,True),fill=(38,54,60),anchor='mm')
d.text((134,134),'Информация для пассажиров',font=f(33,True),fill=(32,52,60))
d.text((134,178),'Вымышленная игровая сеть',font=f(24),fill=(78,95,101))
for y,name,desc in [(263,'РАСПИСАНИЕ','Игровые рейсы и остановки — F2'),(345,'КАРТА','Игровой атлас — F10')]:
 d.line((38,y-17,988,y-17),fill=(179,190,183),width=2);d.text((42,y),name,font=f(25,True),fill=(45,70,76));d.text((986,y),desc,font=f(24),fill=(54,72,78),anchor='ra')
d.rectangle((0,438,1024,480),fill=(34,58,66));d.text((36,447),'MAINLINES • СИМУЛЯЦИЯ • НЕ ФАКТИЧЕСКОЕ РАСПИСАНИЕ',font=f(20),fill=(239,241,235))
im.save(r/'game/assets/cab/platform10_info.webp',quality=91,method=6)
