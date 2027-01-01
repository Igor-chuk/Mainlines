#!/usr/bin/env python3
"""Original bilingual, fictional civilian passenger-information enamel plate."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
im=Image.new('RGB',(1024,352),(229,228,214));d=ImageDraw.Draw(im)
def f(n,heavy=False):
 return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans'+('-Bold' if heavy else '')+'.ttf',n)
d.rectangle((0,0,1023,99),fill=(43,67,79))
d.rectangle((12,12,95,88),fill=(223,167,73))
d.text((53,47),'i',font=f(63,True),fill=(36,57,65),anchor='mm')
d.text((126,16),'MAINLINES',font=f(51,True),fill=(242,242,229))
d.text((996,52),'ИНФОРМАЦИЯ',font=f(27,True),fill=(239,239,222),anchor='rm')
d.text((44,123),'Пригородные поезда',font=f(56,True),fill=(41,62,70))
d.text((47,201),'Suburban services',font=f(32),fill=(76,84,86))
d.line((44,255,980,255),fill=(156,159,148),width=3)
d.text((45,276),'Игровая сеть • Fictional passenger network',font=f(24),fill=(87,91,88))
im.save(root/'game/assets/cab/station29_information.webp',quality=93,method=6)
