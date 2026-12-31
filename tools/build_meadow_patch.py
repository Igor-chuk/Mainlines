#!/usr/bin/env python3
"""Low-cost 3D grass verge cards using the official CC0 grass tuft atlas."""
from build_vegetation_assets import *
manifest.update(json.loads((out/'asset_manifest.json').read_text()))
def main():
 im=atlas_rgba('grass_medium_01','alpha','diffuse')
 # The source texture contains actual individual blades and full tuft cutouts.
 # Crop the lower-row tuft atlas (not the planar whole photograph/background).
 src=im.crop((80,640,1024,1024));atlas=Image.new('RGBA',(512,256));src.thumbnail((512,256),Image.Resampling.LANCZOS);atlas.alpha_composite(src,(0,0))
 # Preserve UV layout of the original whole texture for authored tufts.
 atlas=im.resize((512,512),Image.Resampling.LANCZOS);atlas.save(out/'meadow_atlas.png',optimize=True)
 rng=np.random.default_rng(20261231)
 V=[];N=[];C=[];UV=[];I=[]
 # The actual patch is eight overlapping independent bunches, three different
 # photographed tuft cutouts, not one flat ground decal.
 tiles=[(.18,.72,.47,.86),(.59,.71,.89,.86),(.30,.87,.49,.995),(.62,.87,.83,.995),(.11,.88,.28,.995)]
 for j in range(10):
  x,z=rng.uniform(-.72,.72,2);h=rng.uniform(.23,.44);w=rng.uniform(.50,.83)
  for k in range(2):
   ag=rng.uniform(0,6.283)+k*np.pi*.5;side=np.array([np.cos(ag),0,np.sin(ag)])*w*.5
   p=np.array([x,.008,z]);up=np.array([.032,h,.02])
   v=np.array([p-side,p+side,p+side+up,p-side+up]);n=normal(np.cross(side,up))
   c=np.tile([.97,.98,.91,1.],(4,1));x0,y0,x1,y1=tiles[(j+k)%len(tiles)]
   uv=np.array([[x0,y1],[x1,y1],[x1,y0],[x0,y0]])
   i=len(V)*4;V.append(v);N.append(np.tile(n,(4,1)));C.append(c);UV.append(uv);I.append([[i,i+2,i+1],[i,i+3,i+2]])
 save('grass_patch',part(np.concatenate(V),np.concatenate(N),np.concatenate(UV),np.concatenate(I),np.concatenate(C)),'meadow_atlas.png')
 (out/'asset_manifest.json').write_text(json.dumps(manifest,indent=2))
if __name__=='__main__':main()
