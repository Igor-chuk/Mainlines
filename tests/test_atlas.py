import ctypes, pathlib, json, math,unittest
from test_service import q,dump,load
ROOT=pathlib.Path(__file__).resolve().parents[1]
cat=json.loads((ROOT/'game/data/atlas.json').read_text())
def pos(s,side=False):
 v=round(s*1000)*2+int(side);return (q(10,v)*.001,q(11,v)*.001,q(12,v)*.001)
class Atlas(unittest.TestCase):
 def tearDown(self):q(230,0)
 def test_all_four_regions_are_actually_connected(self):
  graph={}
  for route in cat['lines'][:7]:
   for a,b in zip(route['cities'],route['cities'][1:]):graph.setdefault(a,set()).add(b);graph.setdefault(b,set()).add(a)
  seen={1};work=[1]
  while work:
   for j in graph[work.pop()]-seen:seen.add(j);work.append(j)
  self.assertEqual(len(seen),18);self.assertIn(16,seen)
 def test_native_paths_platforms_and_streaming(self):
  for index,line in enumerate(cat['lines'],2):
   id=line.get('map_id',index);self.assertEqual(q(230,id),1)
   n=len(line['cities']);self.assertEqual(q(234),2*n);self.assertEqual([q(235,i) for i in range(2*n)],line['cities']+list(reversed(line['cities'])))
   self.assertEqual(q(237),line['gauge_mm']);self.assertEqual(q(238),line['power'])
   length=q(14)*.001;self.assertAlmostEqual(math.dist(pos(.001),pos(length-.001)),.002,delta=.003)
   for ss in range(0,int(length),29):self.assertAlmostEqual(math.dist(pos(ss),pos(ss+2)),2,delta=.025)
   for k in range(2*n):
    s=q(15,k)*.001
    self.assertAlmostEqual(math.dist(pos(s-145),pos(s+28)),173,delta=.25)
   for k in range(n):
    a=pos(q(15,k)*.001-72);b=pos(q(15,2*n-k-1)*.001-72)
    self.assertAlmostEqual(math.dist(a,b),22.,delta=.35)
   echoes=[q(245,b) for b in range(q(17))];self.assertGreater(sum(x>=0 for x in echoes),q(17)*.55)
 def test_actual_compatible_roster(self):
  for id in range(2,9):
   q(230,id)
   if id in (2,6):
    self.assertEqual([q(241,i) for i in range(3)],[1]*3);self.assertEqual([q(107,i) for i in range(3)],[6]*3);self.assertTrue(q(2,0))
   if id in (3,5,8):self.assertEqual(q(239,0),2);self.assertEqual(q(239,1),0);self.assertEqual([q(107,i) for i in range(3)],[7]*3 if id in (3,8) else [1]*3)
   q(230,id|256);self.assertEqual([q(241,i) for i in range(3)],[1]*3);self.assertEqual([q(107,i) for i in range(3)],[0,1,0])
   self.assertEqual(q(240),1);q(1,5000);self.assertGreater(q(114,0),25000);state=dump();q(230,id);self.assertFalse(load(state))
 def test_actual_journeys_all_directions(self):
  rows=[]
  for id in range(2,9):
   q(230,id);st=q(234)//2
   if id==7:
    self.assertFalse(any(q(241,i) for i in range(3)));continue
   if id==5:
    for _ in range(40):q(1,6000)
    self.assertGreater(q(117,0),0);self.assertEqual(sum(q(109,i) for i in range(3)),0)
    self.assertEqual(q(24)+q(37),0);continue
   seen=[];max_error=0.;prev=q(114,0);sim_s=0
   for j in range(10500):
    q(1,60);sim_s+=1;dist=q(114,0)
    self.assertTrue(0<=dist-prev<55000);prev=dist
    if q(111,0) and q(109,0) and q(113,0)>=0:
     s=q(113,0)
     if not seen or seen[-1]!=s:seen.append(s)
    if len(seen)>=2*st:break
   self.assertEqual(seen,list(range(1,2*st))+[0],(id,seen,sim_s))
   self.assertEqual(sum(q(116,i) for i in range(3)),0);self.assertEqual(q(24)+q(37),0)
   rows.append(dict(line=id,seconds=sim_s,actual_km=round(q(114,0)*.000001,3),stops=len(seen),passenger_arrivals=q(220)))
  print('ATLAS_NATIVE_TRIPS',json.dumps(rows))
