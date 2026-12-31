#!/usr/bin/env python3
"""Compare exact resident FreeCager CPU projections on old/new game cameras."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import json,sys,math
new,old,out=map(Path,sys.argv[1:4]);out.mkdir(parents=True,exist_ok=True)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(n,b=False):return ImageFont.truetype(bold if b else font,n)
def board(name,title,subtitle,rows):
    w,h=920,518;pad=23;g=17;header=109;foot=58;ch=39
    W=2*w+g+2*pad;H=header+math.ceil(len(rows)/2)*(h+ch+g)+foot
    im=Image.new('RGB',(W,H),'#142129');d=ImageDraw.Draw(im)
    d.text((pad,12),title,font=F(39,True),fill='#e5eeec');d.text((pad,67),subtitle,font=F(20),fill='#90d4c6')
    for i,(base,folder,stem,label) in enumerate(rows):
        p=base/folder/'render'/(stem+'.png')
        m=json.loads((p.parent/'manifest.json').read_text())
        assert m['source']=='exact resident mesh and transforms; CPU diagnostic',m
        source=Image.open(p).convert('RGB');assert source.size==(w,h),source.size
        x=pad+(i%2)*(w+g);y=header+(i//2)*(h+ch+g)
        d.text((x,y),label,font=F(23,True),fill='#e5eeec');im.paste(source,(x,y+ch))
    d.text((pad,H-47),'Точные resident-меши FreeCager · CPU-проекция геометрии, НЕ GPU-скриншот · без PBR и нового света · не сравнение FPS.',font=F(18),fill='#aebdbb')
    im.save(out/name,quality=94,optimize=True,subsampling=0)
board('Mainlines-0.5.3-Ivolga-before-after.jpg','MAINLINES  /  ЭГЭ2Тв 3.0: ДО И ПОСЛЕ','Тот же шестивагонный игровой состав; идентичные камеры. 0.5.2 слева, 0.5.3 справа.',
    [(base,folder,stem,f'{ver} · {label}') for stem,label in [('iv_nose','Передняя и боковая форма'),('iv_front','Маска и оптика'),('iv_salon','Салон'),('iv_cab','Игровая кабина')] for base,folder,ver in [(old,'ivolga','0.5.2'),(new,'final-iv','0.5.3')]])
board('Mainlines-0.5.3-Tverskaya-Zastava.jpg','MAINLINES  /  ТВЕРСКАЯ ЗАСТАВА','Общественная композиция: вокзал, сквер, памятник, условная трамвайная петля; не копия инженерной схемы.',
    [(old,'belorussky','landmark','0.5.2 · общий фасад'),(new,'final-square','landmark','0.5.3 · та же камера'),
    (new,'final-square','square_eye','0.5.3 · взгляд с уровня глаз'),(new,'final-square','square_oblique','0.5.3 · косой вид площади')])
board('Mainlines-0.5.3-Environment-before-after.jpg','MAINLINES  /  ОКРУЖЕНИЕ: ДО И ПОСЛЕ','Идентичные игровые камеры и маршруты; уточнены профильные конструкции и растительность.',
    [(old,'moscow-new','panorama','0.5.2 · Москва'),(new,'final-moscow','panorama','0.5.3 · Москва'),
    (old,'quality-rural-old','landscape','0.5.2 · Иркутск / лес'),(new,'final-land','landscape','0.5.3 · Иркутск / лес'),
    (old,'quality-rural-old','outskirts','0.5.2 · придорожная долина'),(new,'final-land','outskirts','0.5.3 · придорожная долина')])
board('Mainlines-0.5.3-Regions.jpg','MAINLINES  /  РЕГИОНАЛЬНАЯ ГЕОМЕТРИЯ','Фрагменты настоящих игровых миров: новые окна, крыши, станции, улицы и дворы. География условно сжата.',
    [(new,folder,stem,label) for folder,city in [('final-gdansk','Гданьск'),('final-minsk','Минск'),('final-lviv','Львов')] for stem,label in [('civic',city+' · с уровня глаз'),('panorama',city+' · панорама')]])
if (new/'final-close'/'render'/'iv_close_3q.png').exists():
    board('Mainlines-0.5.3-Ivolga-close-D3.jpg','MAINLINES  /  ИВОЛГА 3.0 ВБЛИЗИ','Контроль конкретной серии: ЭГЭ2Тв 3.0 · игровой D3 · художественная аппроксимация габарита.',
          [(new,'final-close','iv_close_3q','3/4 · маска, линзы, нижняя форма'),(new,'final-close','iv_close_side','Боковой профиль · окна кабины, двери, тележки')])
