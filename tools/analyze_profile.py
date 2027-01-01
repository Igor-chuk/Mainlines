#!/usr/bin/env python3
"""Independent offline scan of frame-to-frame wall time, derived from raw CSV."""
import csv,json,math,re,sys
from pathlib import Path
p=Path(sys.argv[1]); j=json.loads(p.read_text())
with p.with_suffix('.csv').open() as f: rows=list(csv.DictReader(f))
a=sorted(int(r['wall_us']) for r in rows)
if not a: raise SystemExit('Empty frame capture')
pick=lambda x: a[max(0,math.ceil(x*len(a))-1)]/1000
one=max(1,math.ceil(.01*len(a))); low=1e6*one/sum(a[-one:]); fps=1e6*len(a)/sum(a)
metrics={'samples':len(a),'seconds':round(sum(a)/1e6,3),'mean_fps':round(fps,2),'one_percent_low_fps':round(low,2),'p50_ms':pick(.5),'p95_ms':pick(.95),'p99_ms':pick(.99),'worst_ms':a[-1]/1000,'frames_over_16_667ms':sum(x>16667 for x in a),'frames_over_33_334ms':sum(x>33334 for x in a),'frames_over_100ms':sum(x>100000 for x in a),'distinct_sample_sectors':len({r['sector'] for r in rows})}
assert j['samples']==len(a) and abs(j['p99_ms']-metrics['p99_ms'])<1e-4 and j['over_100ms']==metrics['frames_over_100ms']
if 'over_16_667ms' in j:assert j['over_16_667ms']==metrics['frames_over_16_667ms'] and j['over_33_334ms']==metrics['frames_over_33_334ms']
# Independently audit the actual optional rendering-server measurements.
# Unsupported or headless samples are -1 and never treated as zero GPU time.
for key,column in [('renderer_cpu_time','renderer_cpu_us'),('renderer_gpu_time','renderer_gpu_us')]:
 if key not in j:continue
 values=sorted(int(r.get(column,-1)) for r in rows if int(r.get(column,-1))>0)
 assert len(values)==j[key]['valid_samples'],(key,'sample count')
 if values:
  for pct in (50,95,99,100):assert abs(j[key][f'p{pct}_ms']-values[math.ceil(pct*len(values)/100)-1]/1000)<1e-4,(key,pct)
 metrics[key]=j[key]
print(json.dumps(metrics,ensure_ascii=False,indent=2))
dimensions=tuple(map(int,re.findall(r'\d+',j.get('window_px',''))))
render_target=tuple(map(int,re.findall(r"\d+",j.get("render_target_px",""))))
adapter=j.get('adapter','').lower()
environ=(j.get('display','').lower()!='headless' and 'a770' in adapter and dimensions==(2560,1440) and j.get('driver','').lower()=='vulkan')
print('Target hardware metadata:', 'matches Arc A770 / Vulkan / QHD' if environ else 'not confirmed; no A770 performance conclusion')
scale=j.get("render_scale_3d")
print("Render profile:",j.get("renderer","not recorded"),"window",dimensions,"target",render_target,"internal scale",scale if scale is not None else "not recorded","optional atmosphere",j.get("lighting_study","not recorded"))
print("Optional exact draw study:",j.get("draw_study","not recorded"),"explicit tiers",j.get("draw_tiers","not recorded"))
print("Optional Greenbelt study:",j.get("greenbelt_study","not recorded"),"geometry ambient",j.get("geometry_ambient","not recorded"))
print("Optional measured memory study:",j.get("memory_study","not recorded"),"compression",j.get("memory15_compression","not recorded"),"shader pruning",j.get("memory15_shader","not recorded"),"exact dedup",j.get("memory15_exact_dedup","not recorded"))
print("Optional Natural D1 verge study:",j.get("natural_verge_study","not recorded"))
print("Optional playable Kuntsevskaya civic study:",j.get("civic_study17","not recorded"))
print("Optional measured local mineral/soil/botany finish:",j.get("civic_material18","not recorded"))
print("Optional coherent station and organic forecourt:",j.get("civic_station19","not recorded"))
print("Optional actual platform and stock surface study:",j.get("platform_study20","not recorded"))
print("Optional calibrated optical envelope:",j.get("envelope_study21","not recorded"),"bounded station reflection",j.get("station_reflection21","not recorded"))
print("Optional actual station perspective:",j.get("perspective_study23","not recorded"))
print("Optional coherent station district:",j.get("district_study24","not recorded"))
print("Optional calibrated daylight and mineral finish:",j.get("daylight_study25","not recorded"))
print("Optional measured local contact and air:",j.get("contact_study26","not recorded"))
print("Optional civic relief and grounded public space:",j.get("civic_relief27","not recorded"))
print("Optional actual local reflection and mineral bounce:",j.get("reflection_study22","not recorded"),j.get("mineral_bounce22","not recorded"),"independent max incremental CPU step (us)",j.get("bounce22_max_step_us","not recorded"))
print("Renderer-reported texture/buffer bytes:",j.get("renderer_texture_bytes","not recorded"),j.get("renderer_buffer_bytes","not recorded"),"(actual backend; not physical A770 when software/headless)")
if j.get("memory_study"):print("Validated derived cache statistics:",j.get("memory15_cache_stats",{}))
if j.get("lighting6"):print("Stage 6 actual profile:",j.get("lighting6_profile",{}),"PBR5B",j.get("pbr5b",False))
if j.get("lighting6_polish_publication"):print("Stage 6B main-thread publication timings (us; not GPU frame time):",j["lighting6_polish_publication"])
if j.get("effects7"):
 e=j["effects7"]
 print("Stage 7 actual visual profile:", {k:e.get(k) for k in ("quality","real_backend","glow","grade","peak_active_particle_budget","actual_effect_on_ticks","field_updates","rejected_fields","actual_car_uploads","mean_tick_us","peak_tick_us","peak_worker_us")})
if scale is not None and float(scale)<.999:print("Scaled QHD output; this is not a full native 2560×1440 shading qualification.")

minimum_sectors=min(32,int(j.get("route_blocks",32)))
print("Route:",j.get("route_name","учебный полигон"),"— measured",metrics["distinct_sample_sectors"],"of",j.get("route_blocks",32),"sectors; this does not certify the full map")
meets=(scale is not None and float(scale)>=.999 and metrics['seconds']>=899 and fps>=60 and low>=45 and metrics['frames_over_100ms']==0 and not j.get('overflow',True) and j.get('focus_not_resident_frames',-1)==0 and metrics['distinct_sample_sectors']>=minimum_sectors)
print('Numeric gate:',('within proposed thresholds' if meets else 'does not establish thresholds') if environ else 'not applicable on this capture')
if j.get("lighting6"):
 steady=meets and render_target==(2560,1440) and metrics["p95_ms"]<=16.667 and metrics["p99_ms"]<=16.667 and metrics["frames_over_33_334ms"]==0
 print("Strict Stage 7 native 60 FPS frame-time gate:" if j.get("effects7") else "Strict Stage 6 native 60 FPS frame-time gate:",("within measured thresholds" if steady else "not established") if environ else "not applicable on this capture")
print('Smooth camera motion and station transitions also require player observation.')
