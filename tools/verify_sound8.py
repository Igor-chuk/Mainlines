#!/usr/bin/env python3
"""Verify actual FreeCager Master output, frame-marked original SFX and exact bank.
No post-normalization, mock audio or offline gameplay reconstruction."""
import argparse,hashlib,json,math,subprocess
from pathlib import Path
import numpy as np
from scipy.io.wavfile import read
from scipy.signal import welch
p=argparse.ArgumentParser();p.add_argument('captures',type=Path);p.add_argument('--output',type=Path,required=True);p.add_argument('--make-clips',action='store_true');p.add_argument('--label',default='');args=p.parse_args()
root=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def db(x):return float(20*np.log10(max(1.e-10,float(x))))
def rms(x):return float(np.sqrt(np.mean(np.asarray(x,dtype=np.float64)**2))) if x.size else 0.
def stats(x,rate):
 if not len(x):return {}
 peak=float(np.max(np.abs(x)))
 return dict(seconds=len(x)/rate,peak_dbfs=db(peak),rms_dbfs=db(rms(x)),clipped_samples=int(np.count_nonzero(np.abs(x)>=.9999)),left_right_difference_rms=rms(x[:,0]-x[:,1]),nonzero_samples=int(np.count_nonzero(x)))
assets=root/'game/assets/sound8';bank=json.loads((assets/'manifest.json').read_text());asset_checks=[]
for name,meta in bank['assets'].items():
 f=assets/meta['file'];assert sha(f)==meta['sha256'] and f.stat().st_size==meta['bytes'],name
 raw=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(f),'-f','f32le','-ac','1','pipe:1']),dtype='<f4')
 assert len(raw)>0 and np.isfinite(raw).all() and np.max(np.abs(raw))<1.,name
 item={'name':name,'sha256':meta['sha256'],'byte_size':meta['bytes'],'duration_s':len(raw)/bank['sample_rate'],'loop':meta['loop'],'decoded_peak_dbfs':db(max(abs(raw)))}
 if meta['loop']:
  diff=np.abs(np.diff(raw));ratio=float(abs(raw[0]-raw[-1])/max(1.e-9,np.quantile(diff,.95)))
  item['seam_to_internal_p95']=ratio
  assert ratio<2.1,(name,ratio)
 asset_checks.append(item)
result={'bank_count':len(asset_checks),'bank_bytes':sum(x['byte_size'] for x in asset_checks),'bank_all_sha_verified':True,'loop_seam_max_relative_p95':max(x.get('seam_to_internal_p95',0.) for x in asset_checks),'bank':asset_checks,'mixes':[]}
for name,title in [('es-final','Mainlines-0.9.0-ES2G-Actual-Mix'),('diesel-final','Mainlines-0.9.0-2TE25KM-Actual-Mix'),('iv-final','Mainlines-0.9.0-Ivolga-3.0-Actual-Mix'),('es-off','Mainlines-0.9.0-Sound-Off-Control')]:
 wav=args.captures/(name+'.wav');doc=args.captures/(name+'.json');receipt=json.loads(doc.read_text());rate,pcm=read(wav);assert rate==44100 and pcm.ndim==2 and pcm.shape[1]==2 and pcm.dtype==np.int16
 x=pcm.astype(float)/32768.;m=receipt['marks'];assert not receipt['failed'] and receipt['marker_dropped_frames']==0
 assert all(int(b['captured_mix_frames'])>=int(a['captured_mix_frames']) for a,b in zip(m,m[1:]))
 info={'file':wav.name,'wav_sha256':sha(wav),'timeline_sha256':sha(doc),'actual_mixed_frames':len(x),'rate':rate,'channels':2,'engine':receipt['engine'],'driver':receipt['driver'],'display':receipt['mode'],'marker_overflow':receipt['marker_dropped_frames'],'frames_capture_minus_record':receipt['marker_capture_frames']-len(x),'full':stats(x,rate),'max_speed_kmh':max(float(q['speed_kmh']) for q in m),'segments':[]}
 assert info['full']['clipped_samples']==0
 if name=='es-off':
  assert not np.count_nonzero(pcm)
  info['actual_sound_off_zero']=True
 else:
  assert info['full']['nonzero_samples']>0 and -40<info['full']['rms_dbfs']<-12 and info['max_speed_kmh']>15
 for i,t in enumerate(m[:-1]):
  begin=int(t['captured_mix_frames']);end=min(len(x),int(m[i+1]['captured_mix_frames']));z=x[begin:end]
  seg={'label':t['label'],'frame':begin,'end_frame':end,'speed_kmh':t['speed_kmh'],'notch':t['notch'],'pressure':t['pressure'],'weather':t['weather'],'actual':stats(z,rate)}
  if t['audio']:
   q=t['audio']['trains'][t['current']]
   seg['source']={k:q[k] for k in ['kind','motor_car','second_motor_car','load','rpm_proxy','doppler','curvature','pressure_delta','near_m','other_stock_occludes','outside_barrier']}
   seg['source']['key']=q['sources']['power_a']['key'];seg['source']['motor_gain']=q['sources']['power_a']['target'];seg['source']['rolling_gain']=q['sources']['roll_lo']['target'];seg['source']['enclosure']=t['audio']['state']['enclosure'] if t['audio']['state'] else None
  if t['label']=='notch8' and name!='es-off':
   ar=z[min(rate*2,len(z)//3):]
   fr,den=welch(ar.mean(axis=1),rate,nperseg=4096)
   parts=[(0,100),(100,300),(300,800),(800,2000),(2000,5000),(5000,15000)]
   seg['band_power_share']=[round(float(den[(fr>=lo)&(fr<hi)].sum()/max(1.e-12,den.sum())),5) for lo,hi in parts]
  if t['label']=='muted' and name!='es-off':
   silent=x[begin+int(.19*rate):min(len(x),begin+int(.89*rate))]
   seg['central_muted_part']=stats(silent,rate);assert np.count_nonzero(silent)==0,(name,'mute')
   if args.make_clips:
    to=args.captures/(title+('-'+args.label if args.label else '')+'.mp3')
    # Straight excerpt of actual waveform up to mute; no level changes,
    # mix layering, soundtrack, or interpolation of the native capture.
    subprocess.run(['ffmpeg','-v','error','-y','-i',str(wav),'-t',str(begin/rate),'-c:a','libmp3lame','-b:a','128k','-map_metadata','-1',str(to)],check=True)
    info['audition_clip']={'name':to.name,'sha256':sha(to),'bytes':to.stat().st_size,'from_frame':0,'to_frame_exclusive':begin,'native_unchanged_gain':True}
  info['segments'].append(seg)
 result['mixes'].append(info)
assert all(z['full']['clipped_samples']==0 for z in result['mixes'])
args.output.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({k:v for k,v in result.items() if k not in ['mixes','bank']},indent=2))
for m in result['mixes']: print(m['file'],m['full']['seconds'],'s peak',m['full']['peak_dbfs'],'RMS',m['full']['rms_dbfs'],'speed',m['max_speed_kmh'],'clip',m['full']['clipped_samples'],'native sound disabled',m.get('actual_sound_off_zero',False),'sample',m.get('audition_clip',{}))
