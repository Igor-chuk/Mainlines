from pathlib import Path
import numpy as np,json,hashlib,collections,math
base=Path('out/iter15-probe')
root=Path((base/'full-path.txt').read_text().strip())
rows=[json.loads(l.split(' ',1)[1]) for l in (base/'full.log').read_text().splitlines() if l.startswith('MAINLINES_TEX15_PROBE ')]
assert len(rows)==len((base/'full-source-list.txt').read_text().splitlines())==108
sha=lambda b:hashlib.sha256(b).hexdigest()
summary=[];approved={};alpha_groups=collections.defaultdict(list);categories=collections.Counter();savings=collections.Counter()
for r in rows:
 i=r['index'];path=r['path']
 if r.get('size_mismatch') or r.get('decompress_failed') or not r.get('compressed'):
  cat='human_color' if r.get('split_human_alpha') else 'normal' if '_normal.' in path else 'arm' if '_arm.' in path else 'albedo'
  rgba=0;w=r['width'];h=r['height']
  for level in range(r['mips']+1):rgba+=w*h*4;w=max(1,w//2);h=max(1,h//2)
  categories[(cat,'raw')]+=1
  summary.append({**r,'kind':cat,'decision':'raw','reason':'actual BC7 decoder changed dimensions/mip payload; exact original dimensions retained','original_rgba8_mip_bytes':rgba,'selected_texture_payload_bytes_excluding_shared_alpha_dedup':rgba})
  continue
 a=np.fromfile(root/f'{i:03d}-original.bin',np.uint8).reshape(-1,4);b=np.fromfile(root/f'{i:03d}-decoded.bin',np.uint8).reshape(-1,4)
 assert a.shape==b.shape and r['compressed'] and r['format_after']==22
 source=Path('game')/path.removeprefix('res://');assert sha(source.read_bytes())==r['source_sha256']
 payload=(root/f'{i:03d}-bc7.bin').read_bytes();assert len(payload)==r['compressed_bytes']
 diff=np.abs(a.astype(np.int16)-b.astype(np.int16))
 cat='human_color' if r.get('split_human_alpha') else 'normal' if '_normal.' in path else 'arm' if '_arm.' in path else 'albedo'
 original_rgba=len(a)*4
 rgb_diff=diff[:,:3]
 alpha_changes=int(np.count_nonzero(diff[:,3]));coverage_changes=int(np.count_nonzero((a[:,3]>=110)!=(b[:,3]>=110)))
 metric={'rgb_mae_code':float(rgb_diff.mean()),'rgb_p99_code':float(np.percentile(rgb_diff,99)),'rgb_max_code':int(rgb_diff.max()),'alpha_changed':alpha_changes,'alpha_threshold_crossings_if_packed':coverage_changes}
 mode='raw';reason='not approved';alpha_sha=None;alpha_bytes=0
 if cat=='normal':
  x=a[:,:3].astype(np.float32)/127.5-1;y=b[:,:3].astype(np.float32)/127.5-1
  x/=np.maximum(1e-8,np.linalg.norm(x,axis=1))[:,None];y/=np.maximum(1e-8,np.linalg.norm(y,axis=1))[:,None]
  angle=np.degrees(np.arccos(np.clip(np.sum(x*y,axis=1),-1,1)))
  metric.update(normal_rms_deg=float(np.sqrt(np.mean(angle**2))),normal_p99_deg=float(np.percentile(angle,99)),normal_max_deg=float(angle.max()))
  ok=metric['normal_rms_deg']<=1.5 and metric['normal_p99_deg']<=4.0 and metric['normal_max_deg']<=12.0 and alpha_changes==0
  reason='normal direction gate' if not ok else 'measured bounded normal direction'
 elif cat=='arm':
  chmean=rgb_diff.mean(0);chp99=np.percentile(rgb_diff,99,axis=0);chmax=rgb_diff.max(0)
  constant_ok=all(int(chmax[c])==0 for c in range(3) if a[:,c].min()==a[:,c].max())
  metric.update(channel_mae=chmean.tolist(),channel_p99=chp99.tolist(),channel_max=chmax.tolist(),constant_channels_exact=constant_ok)
  ok=np.max(chmean)<=1.0 and np.max(chp99)<=5 and np.max(chmax)<=16 and chp99[2]<=2 and chmax[2]<=8 and constant_ok and alpha_changes==0
  reason='physical AO/roughness/metal gate' if not ok else 'bounded independent scalar channels'
  # Exact RG8 upload is lossless if actual blue is zero and alpha opaque.
  if not ok and np.max(a[:,2])==0 and np.min(a[:,3])==255:
   mode='rg8_exact';reason='exact zero blue and opaque alpha retained by RG8 sampling';metric['exact_rg8_payload_sha256']=sha(np.ascontiguousarray(a[:,:2]).tobytes());metric['exact_rg8_payload_bytes']=len(a)*2
 elif cat=='human_color':
  visible=a[:,3]>=110
  vd=rgb_diff[visible];psnr=20*math.log10(255/max(1e-8,math.sqrt(float((vd.astype(np.float32)**2).mean()))))
  metric.update(visible_rgb_mae=float(vd.mean()),visible_rgb_p99=float(np.percentile(vd,99)),visible_rgb_max=int(vd.max()),visible_rgb_psnr_db=psnr)
  ok=metric['visible_rgb_mae']<=1.0 and metric['visible_rgb_p99']<=5 and metric['visible_rgb_max']<=36 and psnr>=40
  alpha=np.ascontiguousarray(a[:,3]).tobytes();alpha_sha=sha(alpha);alpha_bytes=len(alpha);alpha_groups[alpha_sha].append(path)
  metric['alpha_exact_mip_sha256']=alpha_sha;metric['alpha_exact_bytes']=alpha_bytes
  reason='visible human color gate' if not ok else 'measured color + lossless separated alpha'
 else:
  psnr=20*math.log10(255/max(1.e-8,math.sqrt(float((rgb_diff.astype(np.float32)**2).mean()))))
  metric['rgb_psnr_db']=psnr
  ok=metric['rgb_mae_code']<=1.4 and metric['rgb_p99_code']<=6 and metric['rgb_max_code']<=24 and psnr>=38 and alpha_changes==0
  reason='diffuse color fidelity gate' if not ok else 'measured bounded diffuse color'
 if ok:mode='bc7_split_alpha' if cat=='human_color' else 'bc7'
 categories[(cat,mode)]+=1
 newbytes=r['compressed_bytes']+(alpha_bytes if mode=='bc7_split_alpha' else 0) if mode.startswith('bc7') else metric['exact_rg8_payload_bytes'] if mode=='rg8_exact' else original_rgba
 savings[cat]+=original_rgba-newbytes
 d={**r,'kind':cat,'decision':mode,'reason':reason,'measured':metric,'compressed_sha256':sha(payload),'original_rgba8_mip_bytes':original_rgba,'selected_texture_payload_bytes_excluding_shared_alpha_dedup':newbytes}
 summary.append(d)
 if mode!='raw':
  approved[path]={'source_sha256':r['source_sha256'],'mode':mode,'width':r['width'],'height':r['height'],'mips':r['mips'],'format':22 if mode.startswith('bc7') else 3,'payload_sha256':d['compressed_sha256'] if mode.startswith('bc7') else metric['exact_rg8_payload_sha256'],'payload_bytes':r['compressed_bytes'] if mode.startswith('bc7') else metric['exact_rg8_payload_bytes'],'original_rgba8_mip_bytes':original_rgba,'measured':metric}
# Exact actual encoder deterministic for three shared representative PBR maps.
small=Path((base/'small-path.txt').read_text().strip())
a=[json.loads(l.split(' ',1)[1]) for l in (base/'small.log').read_text().splitlines() if l.startswith('MAINLINES_TEX15_PROBE ')]
det={}
for r in a:
 if '/people/' in r['path']:continue
 match=next(d for d in summary if d['path']==r['path'])
 det[r['path']]=sha((small/f"{r['index']:03d}-bc7.bin").read_bytes())==match['compressed_sha256']
assert all(det.values())
metadata={'engine_sha256':sha(Path('runtime/freecager-editor').read_bytes()),'source_probe_count':len(rows),'decisions':dict((f'{cat}/{mode}',n) for (cat,mode),n in categories.items()),'estimated_full_source_rgba_equiv_lower_bound_savings_before_alpha_dedup':dict(savings),'human_alpha_groups':dict(alpha_groups),'representative_same_engine_compression_deterministic':det,'accepted':approved,'all_measured':summary,'thresholds':{'albedo':'MAE<=1.4 codes, p99<=6, max<=24, PSNR>=38, exact alpha','normal':'RMS<=1.5deg, p99<=4deg,max<=12deg,exact alpha','ARM':'per channel MAE<=1,p99<=5,max<=16; metallic p99<=2,max<=8, all constant channels exact and alpha exact','human':'visible color MAE<=1,p99<=5,max<=36,PSNR>=40, lossless separate actual alpha mip chain'},'limitations':'All test numbers from real pinned-runtime decoded complete mip data. Actual GPU residency and rendered image still require native proof.'}
(base/'measured.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+'\n')
print('Decisions',metadata['decisions'])
print('Estimated RGBA-equivalent saves MiB', {k:round(v/1048576,2)for k,v in savings.items()})
print('Actual mip alpha groups',[(k[:8],v)for k,v in alpha_groups.items()])
print('Accepted paths',[(p.split('/')[-1],d['mode'])for p,d in approved.items()])
