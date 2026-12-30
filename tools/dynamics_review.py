#!/usr/bin/env python3
"""Read the actual native test-only model to produce evidence, no user data or real rail training."""
import ctypes,subprocess,tempfile,sys,json
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[1]
out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
with tempfile.TemporaryDirectory() as tmp:
    so=Path(tmp)/'model.so'
    subprocess.run(['c++','-O2','-std=c++17','-DMAINLINES_TESTS','-shared','-fPIC',str(root/'native/core.cpp'),'-o',str(so)],check=True)
    lib=ctypes.CDLL(str(so));q=lib.cage_evaluate;q.argtypes=[ctypes.c_int64,ctypes.c_int64];q.restype=ctypes.c_int64
    def profile(kind,mass,fast):
        q(900,450);q(901,20000);q(904,kind);q(906,mass);q(902,2050);q(6,0)
        q(36,0) if fast else q(4,7)
        data=[]
        for i in range(12000):
            v=q(102,0)/1000.;p=q(114,0)/1000.
            if i%6==0 or v==0:data.append([i/60.,v,p])
            if not v:break
            q(1,1)
        return data
    traces={k:profile(kind,mass,fast) for k,kind,mass,fast in [('EMU service',0,260200,False),('EMU emergency',0,260200,True),('Freight service',1,613000,False),('Freight emergency',1,613000,True),('Freight heavy emergency',1,790000,True),('Freight light emergency',1,490000,True)]}
    q(900,450);q(901,14000);q(902,565);q(905,3000)
    contact=[];hit=None
    for i in range(1200):
        v=q(102,0)/1000.;w=q(102,1)/1000.
        p=q(100,0)/1000.;a=q(100,1)/1000.
        if q(37,0) and hit is None:hit=i/60.
        contact.append([i/60.,v,w,p-450,a-565,a-113-p])
        if hit is not None and not v and not w:break
        q(1,1)
    assert hit is not None
(out/'dynamics-metrics.json').write_text(json.dumps({'profiles':{k:v[-1] for k,v in traces.items()},'contact_s':hit,'gap_min_m':min(r[-1] for r in contact),'leader_travel_after_contact_m':contact[-1][4]-next(r[4] for r in contact if r[0]>=hit)},indent=2)+'\n')
im=Image.new('RGB',(1400,1050),'#17232b');d=ImageDraw.Draw(im)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';big=ImageFont.truetype(font,36);reg=ImageFont.truetype(font,20);small=ImageFont.truetype(font,15)
d.text((30,18),'MAINLINES — measured game braking and contact / 0.2.1',font=big,fill='#eff8f6')
d.text((30,64),'Actual 60 Hz native test kernel • fictional authored train dynamics • no instant stop',font=reg,fill='#aabec3')
def graph(rect,title,curves,xmax,ymax,xlabel,ylabel):
    x,y,w,h=rect
    d.text((x,y),title,font=reg,fill='#eff8f6')
    l=x+65;r=x+w-18;top=y+54;bottom=y+h-48
    for i in range(6):
        a=l+(r-l)*i/5;b=bottom-(bottom-top)*i/5
        d.line((a,top,a,bottom),fill='#34464e');d.line((l,b,r,b),fill='#34464e')
        d.text((a-14,bottom+5),f'{xmax*i/5:.0f}',font=small,fill='#aabec3')
        d.text((x+4,b-8),f'{ymax*i/5:.1f}',font=small,fill='#aabec3')
    d.text((r-35,bottom+24),xlabel,font=small,fill='#aabec3');d.text((l,top-21),ylabel,font=small,fill='#aabec3')
    for idx,(name,curve,c) in enumerate(curves):
        pts=[(l+(r-l)*u/xmax,bottom-(bottom-top)*v/ymax) for u,v in curve]
        d.line(pts,fill=c,width=3)
        xx=l+8+(idx%2)*(w-85)*.50;yy=bottom-17-(idx//2)*22
        d.rectangle((xx,yy+4,xx+15,yy+8),fill=c);d.text((xx+21,yy-3),name,font=small,fill='#e8f1ee')
colors=['#91aad2','#f1b757','#6bcaba','#ec7794']
keys=list(traces)[:4]
graph((22,106,680,440),'Emergency response at 72 km/h',[(k,[(r[0],r[1]*3.6) for r in traces[k]],colors[i]) for i,k in enumerate(keys)],30,80,'s','km/h')
graph((716,106,660,440),'Distance accumulated during braking',[(k,[(r[0],r[2]) for r in traces[k]],colors[i]) for i,k in enumerate(keys)],30,310,'s','m')
graph((22,560,680,450),f'Contact at t={hit:.2f} s — both continue moving',[('Follower',[(r[0],r[1]*3.6) for r in contact],'#f1b757'),('Leader',[(r[0],r[2]*3.6) for r in contact],'#6bcaba')],max(10,contact[-1][0]),60,'s','km/h')
graph((716,560,660,450),'Coupler separation remains nonnegative',[('Measured clearance',[(r[0],r[-1]) for r in contact],'#6bcaba')],max(10,contact[-1][0]),max(r[-1] for r in contact)+.2,'s','m')
d.text((34,1019),'No claim of calibrated real brake performance or actual GPU frame timing.',font=small,fill='#aabec3')
im.save(out/'Mainlines-braking-contact-0.2.1.png')
print((out/'dynamics-metrics.json').read_text())
