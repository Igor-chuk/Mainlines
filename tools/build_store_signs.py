#!/usr/bin/env python3
"""Original fictional generic storefront signage, not actual brand logos."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import sys
p=Path(sys.argv[1]);p.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for i,(word,bg,fg) in enumerate([('ПЕКАРНЯ',(90,57,38),(236,216,178)),('КАФЕ',(46,67,61),(232,226,204)),('МАГАЗИН',(51,65,84),(224,227,222)),('ЦВЕТЫ',(94,70,83),(237,226,228))],30):
 im=Image.new('RGB',(512,96),bg);d=ImageDraw.Draw(im);d.rounded_rectangle((4,4,507,91),radius=9,outline=fg,width=2)
 f=ImageFont.truetype(font,43);bounds=d.textbbox((0,0),word,font=f);w=bounds[2]-bounds[0];h=bounds[3]-bounds[1]
 d.text(((512-w)/2,(96-h)/2-bounds[1]),word,font=f,fill=fg);im.save(p/f'sign_{i}.webp','WEBP',quality=93,method=6)
