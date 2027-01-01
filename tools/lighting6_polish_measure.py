#!/usr/bin/env python3
"""Independent linear-light integration of the exact bundled CC0 HDR.
Calibrates the hemispheric normalization used by the Stage 6B sky.
This is source radiometry in relative renderer units, not a lux
measurement, GPU render, screenshot grade, or visual quality score.
"""
import json, hashlib, math
from pathlib import Path
import numpy as np
from daylight25_measure import load_rgbe

P=Path(__file__).resolve().parents[1]/'game/assets/material_slice/sky48_2k.hdr'
RGB=load_rgbe(P)
H,W,_=RGB.shape
Y=np.array([.2126,.7152,.0722])
source_u,source_v=1218.5/2048,239.5/1024
source_elev=np.pi*(.5-source_v)
def sample(u,v):
    x=np.mod(u,1)*W-.5;y=np.clip(np.asarray(v)*H-.5,0,H-1)
    xi=np.floor(x).astype('int64');yi=np.floor(y).astype('int64')
    wx=x-xi;wy=y-yi
    return ((RGB[yi,xi%W]*(1-wx)[...,None]+RGB[yi,(xi+1)%W]*wx[...,None])*(1-wy)[...,None]+
            (RGB[np.minimum(yi+1,H-1),xi%W]*(1-wx)[...,None]+RGB[np.minimum(yi+1,H-1),(xi+1)%W]*wx[...,None])*wy[...,None])
def smooth(x):
    x=np.clip(x,0,1);return x*x*(3-2*x)
ann=sum(sample(np.array(source_u+du),np.array(source_v+dv)) for du,dv in [(0.011,0.),(-.011,0.),(0.,.012),(0.,-.012)])*.25
def integral(deg):
    n,m=512,1024;h=(np.arange(n//2)+.5)*np.pi/n
    az=(np.arange(m)+.5)*2*np.pi/m
    e=np.deg2rad(deg)
    w=np.where(h<e,smooth(h/e),1-smooth((h-e)/(np.pi*.5-e)))
    mh=np.clip(h+(source_elev-e)*w,-np.pi*.5,np.pi*.5)
    u,v=np.broadcast_arrays(az[None,:]/(2*np.pi)+source_u,.5-mh[:,None]/np.pi)
    r=sample(u,v)
    cosine=np.sin(mh[:,None])*np.sin(source_elev)+np.cos(mh[:,None])*np.cos(source_elev)*np.cos(2*np.pi*(u-source_u))
    a=np.arccos(cosine.clip(-1,1))
    fade=smooth((a-.031416)/(.041888-.031416))[...,None]
    r=np.minimum(4,ann*(1-fade)+r*fade)
    b=(r*(np.sin(h)*np.cos(h))[:,None,None]).sum((0,1))*(np.pi/n)*(2*np.pi/m)/np.pi
    return {"elevation_deg":deg,"disk_removed_capped_rgb":b.tolist(),"luminance":float(b@Y),"relative_normalizer_error":float((b@Y)/.47388-1)}
s=[integral(deg) for deg in (39.,43.,48.)]
assert hashlib.sha256(P.read_bytes()).hexdigest()=="5244534e9cf5b606f2ff513aa00ddb161b0a4826ffd88a0d3bd03ac29247d198"
assert abs(s[0]['relative_normalizer_error'])<.015 and all(abs(x['relative_normalizer_error'])<.15 for x in s)
print(json.dumps({"relative_not_absolute_lux":True,"normalizer":.47388,"source_sha256":hashlib.sha256(P.read_bytes()).hexdigest(),"results":s},indent=2))
