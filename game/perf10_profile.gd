extends RefCounted
# Opt-in bounded histograms of measured wall and *this thread* CPU time.
# Neither an accelerated headless frame interval nor CPU work is GPU FPS.
# The production path never allocates or updates these histograms.
class Bucket:
 var count:=0
 var wall_total:=0
 var cpu_total:=0
 var wall_max:=0
 var cpu_max:=0
 var cpu_count:=0
 var quantum:=50
 var wall:=PackedInt64Array()
 var cpu:=PackedInt64Array()
 func _init(width:int):
  quantum=width;wall.resize(4096);cpu.resize(4096)
 func add(w:int,c:int):
  w=maxi(0,w);count+=1;wall_total+=w;wall_max=maxi(wall_max,w);wall[mini(w/quantum,4095)]+=1
  if c>=0:cpu_count+=1;cpu_total+=c;cpu_max=maxi(cpu_max,c);cpu[mini(c/quantum,4095)]+=1
 func percentile(rows:PackedInt64Array,n:int,part:float,mx:int)->int:
  if n==0:return -1
  var target:=ceili(n*part);var total:=0
  for j in rows.size():
   total+=rows[j]
   if total>=target:return mx if j==4095 else mini(mx,(j+1)*quantum)
  return mx
 func receipt()->Dictionary:
  return {"samples":count,"cpu_samples":cpu_count,"bin_us":quantum,"wall_total_us":wall_total,"cpu_total_us":cpu_total,"wall_p50_upper_us":percentile(wall,count,.5,wall_max),"wall_p95_upper_us":percentile(wall,count,.95,wall_max),"wall_p99_upper_us":percentile(wall,count,.99,wall_max),"wall_max_us":wall_max,"cpu_p50_upper_us":percentile(cpu,cpu_count,.5,cpu_max),"cpu_p95_upper_us":percentile(cpu,cpu_count,.95,cpu_max),"cpu_p99_upper_us":percentile(cpu,cpu_count,.99,cpu_max),"cpu_max_us":cpu_max}
var detail:=false
var outliers:Dictionary={}
var job_phases:Array=[]
var job_mark_cpu:=-1
var job_mark_wall:=0
var clock:RefCounted
var stats:Dictionary={}
var worker_stats:Dictionary={}
var worker_mutex:=Mutex.new()
var active:=false
var frame_total:=0
var frame_cpu:=-1
var mark_wall:=0
var mark_cpu:=-1
var last_frame_wall:=0
var last_frame_cpu:=-1
var previous_active:=false
func _init(c:RefCounted,want_detail:bool=false):clock=c;detail=want_detail
func cpu()->int:
 return clock.sample(286,0)
func add(tag:String,w:int,c:int,worker:bool=false):
 if worker:worker_mutex.lock()
 var dict:Dictionary=worker_stats if worker else stats
 var b:Bucket=dict.get(tag)
 if b==null:b=Bucket.new(2000 if worker else 50);dict[tag]=b
 b.add(w,c)
 if worker:worker_mutex.unlock()
func delta_cpu(c0:int,c1:int)->int:return c1-c0 if c0>=0 and c1>=c0 else -1
func begin_frame(enabled:bool,w:int,interval_us:int):
 active=enabled
 var c:=cpu()
 if active and previous_active and interval_us>0:add("main_interval",interval_us,delta_cpu(last_frame_cpu,c))
 previous_active=active;last_frame_wall=w;last_frame_cpu=c
 frame_total=w;frame_cpu=c;mark_wall=Time.get_ticks_usec();mark_cpu=cpu()
func cut(tag:String):
 if not active:return
 var w:=Time.get_ticks_usec();var c:=cpu();add(tag,w-mark_wall,delta_cpu(mark_cpu,c))
 mark_wall=Time.get_ticks_usec();mark_cpu=cpu()
func finish_frame():
 if not active:return
 var w:=Time.get_ticks_usec();var c:=cpu();add("process_total",w-frame_total,delta_cpu(frame_cpu,c))
func outlier(family:String,row:Dictionary):
 if not detail:return
 if not outliers.has(family):outliers[family]=[]
 var rows:Array=outliers[family]
 if rows.size()<30 or int(row.cpu_us)>int(rows[-1].cpu_us):
  rows.append(row);rows.sort_custom(func(a,b):return int(a.cpu_us)>int(b.cpu_us))
  if rows.size()>30:rows.resize(30)
func job_begin():
 if not detail:return
 job_phases=[];job_mark_cpu=cpu();job_mark_wall=Time.get_ticks_usec()
func job_cut(tag:String):
 if not detail:return
 var c:=cpu();var w:=Time.get_ticks_usec();job_phases.append([tag,delta_cpu(job_mark_cpu,c),w-job_mark_wall]);job_mark_cpu=cpu();job_mark_wall=Time.get_ticks_usec()
func job_done(job:Dictionary,entry:Dictionary,w:int,c:int):
 if not detail:return
 job_cut("remaining")
 if c<1250:return
 var name:String=String(job.get("rawkey",job.get("key",job.kind)))
 var count:=0
 if job.kind=="surface":count=entry.scenery.chunks[job.key][job.chunk][Mesh.ARRAY_VERTEX].size()
 elif job.kind=="instances":count=entry.scenery.groups[job.rawkey].size()/16
 outlier("publication",{"job":name,"kind":job.kind,"cell":entry.id,"count":count,"cpu_us":c,"wall_us":w,"phase_cpu_wall_us":job_phases.duplicate(true)})
func receipt()->Dictionary:
 var main:Dictionary={};var worker:Dictionary={}
 for k in stats:main[k]=stats[k].receipt()
 worker_mutex.lock()
 for k in worker_stats:worker[k]=worker_stats[k].receipt()
 worker_mutex.unlock()
 return {"main":main,"worker":worker,"thread_cpu_supported":cpu()>=0,"detail_outliers":outliers,"units":"microseconds; bucket upper-bound quantiles, exact maxima; CPU wall across same host; headless is not GPU FPS"}
