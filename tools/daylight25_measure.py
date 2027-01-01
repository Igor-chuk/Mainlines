#!/usr/bin/env python3
"""Measure the bundled licensed HDR sky, not a tone-mapped screenshot.
Optional developer QA (NumPy); not required by the game. Projected
irradiance is divided by pi so a constant radiance yields itself.
Units remain relative; no measured lux claim.
"""
from pathlib import Path
import hashlib, json, math
import numpy as np

def load_rgbe(p):
    with p.open('rb') as f:
        assert f.readline().startswith(b'#?RADIANCE')
        while f.readline().strip():
            pass
        _, h, _, w = f.readline().split()
        h,w=int(h),int(w)
        a=np.empty((h,w,4),np.uint8)
        for y in range(h):
            assert f.read(4)==bytes((2,2,w>>8,w&255))
            for c in range(4):
                x=0
                while x<w:
                    n=f.read(1)[0]
                    if n>128:
                        count=n-128
                        a[y,x:x+count,c]=f.read(1)[0];x+=count
                    else:
                        assert n>0
                        a[y,x:x+n,c]=np.frombuffer(f.read(n),np.uint8);x+=n
                assert x==w
        assert not f.read(1)
    rgb=a[...,:3].astype(float)*np.exp2(a[...,3:].astype(float)-136)
    return rgb

def measure(path):
    rgb=load_rgbe(path);h,w,_=rgb.shape
    weights=np.array([.2126,.7152,.0722]);lum=rgb@weights
    i,j=np.unravel_index(lum.argmax(),lum.shape)
    theta=(np.arange(h)+.5)*np.pi/h;phi=(np.arange(w)+.5)*2*np.pi/w
    sl=np.sin(theta)[:,None];cl=np.cos(theta)[:,None]
    cosg=sl*np.sin(theta[i])*np.cos(phi-phi[j])+cl*np.cos(theta[i])
    omega=sl*(np.pi/h)*(2*np.pi/w)
    mask=cosg>np.cos(np.deg2rad(2.))
    direct=(rgb*omega[...,None]*np.maximum(cosg,0)[...,None]*mask[...,None]).sum((0,1))/np.pi
    diffuse=(rgb*omega[...,None]*np.maximum(cl,0)[...,None]*(~mask)[...,None]).sum((0,1))/np.pi
    legacy=(np.minimum(rgb*1.18,1.85)*omega[...,None]*np.maximum(cl,0)[...,None]).sum((0,1))/np.pi*.32
    # Match the shader's solar obscuration and capped diffuse sample.
    # Pixel-center approximation to bilinearly filtered sky; not an
    # assertion of absolute irradiance from a real camera.
    uv=np.array([(j+.5)/w,(i+.5)/h])
    def sample(offset):
        x,y=(uv+offset)*[w,h]-.5
        a,b=math.floor(x),math.floor(y);u,v=x-a,y-b
        return (rgb[b,a]*(1-u)+rgb[b,a+1]*u)*(1-v)+(rgb[b+1,a]*(1-u)+rgb[b+1,a+1]*u)*v
    annulus=sum(sample(x) for x in ([.011,0],[-.011,0],[0,.012],[0,-.012]))*.25
    g=np.arccos(np.clip(cosg,-1,1))
    fade=np.clip((g-.031416)/(.041888-.031416),0,1)
    fade=fade*fade*(3-2*fade)
    calibrated=np.minimum(annulus*(1-fade[...,None])+rgb*fade[...,None],4.)
    calibrated_horizontal=(calibrated*omega[...,None]*np.maximum(cl,0)[...,None]).sum((0,1))/np.pi*(2.38/direct[1])*.94
    data={"source_sha256":hashlib.sha256(path.read_bytes()).hexdigest(),"size":[w,h],"peak_pixel":[int(j),int(i)],"max_relative_luminance":float(lum.max()),"disk_half_angle_deg":2.,"direct_normal_rgb":direct.tolist(),"diffuse_horizontal_rgb":diffuse.tolist(),"diffuse_direct_luminance_ratio":float(diffuse@weights/(direct@weights)),"legacy_approx_horizontal_rgb":legacy.tolist(),"calibrated_approx_horizontal_rgb":calibrated_horizontal.tolist(),"approx_horizontal_ratio_new_old":float(calibrated_horizontal@weights/(legacy@weights)),"relative_not_lux":True}
    assert [int(j),int(i)]==[1218,239]
    assert np.allclose(direct,[1.41313564,1.42521964,1.29890020],rtol=0,atol=1e-7)
    assert np.allclose(diffuse,[.41010082,.47376045,.68667525],rtol=0,atol=1e-7)
    return data

if __name__=="__main__":
    p=Path(__file__).resolve().parents[1]/"game/assets/material_slice/sky48_2k.hdr"
    print(json.dumps(measure(p),indent=2))
