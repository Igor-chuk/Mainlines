"""Stage 9A native civilian game routes and independent stock, no real rail operation."""
import json, math, unittest
from test_service import q,dump,load
from test_atlas import pos
class Expansion9(unittest.TestCase):
 def tearDown(self):q(230,0)
 def test_historical_freight_selection_preserves_old_park(self):
  q(230,0);old=dump();self.assertEqual(q(107,1),1);self.assertEqual(q(122,1),113000)
  self.assertTrue(q(275,3));self.assertEqual((q(107,1),q(122,1),q(30,3)),(3,109300,7));self.assertEqual((q(31,(3<<4)|0),q(31,(3<<4)|1)),(18150,18150))
  state=dump();self.assertTrue(load(old));self.assertEqual(q(107,1),1);self.assertTrue(load(state));self.assertEqual(q(107,1),3)
 def test_formations_compatibility_and_wire(self):
  for line,default in [(21,4),(22,5)]:
   self.assertTrue(q(230,line));self.assertEqual(q(107,0),default);self.assertEqual(q(277),line-20)
   self.assertEqual((q(239,4),q(239,5),q(237)),(0,0,1520));self.assertEqual(q(238),line-20)
   for kind,n,len_,doors in [(4,10,250390,15),(5,8,201000,13)]:
    self.assertTrue(q(278,kind));self.assertEqual([q(107,i) for i in range(3)],[kind]*3);self.assertEqual(q(30,kind),n);self.assertEqual(q(122,0),len_)
    self.assertEqual(sum(q(31,(kind<<4)|j) for j in range(n)),len_);self.assertEqual(q(156,0),(1<<doors)-1)
    backs=[q(33,(kind<<8)|j) for j in range(doors)];self.assertEqual(backs,sorted(set(backs)));self.assertLess(backs[-1],len_);self.assertEqual(q(33,(kind<<8)|doors),-1)
    snap=dump();other=5 if kind==4 else 4;self.assertTrue(q(278,other));self.assertTrue(load(snap));self.assertEqual(q(279),kind);self.assertEqual(dump(),snap)
   q(1,60);self.assertFalse(q(278,4));self.assertFalse(q(275,3));state=dump();q(230,22 if line==21 else 21);self.assertFalse(load(state))
  q(230,0);self.assertFalse(q(278,4));self.assertTrue(q(239,4)&4)
 def test_extended_platforms_and_both_endpoints(self):
  for line,citylist in [(21,[9,50,51,52,53]),(22,[9,50,54,53])]:
   q(230,line);self.assertEqual([q(235,j) for j in range(q(234))],citylist+citylist[::-1]);self.assertGreater(q(244),30_000_000)
   for k in range(q(234)):
    s=q(15,k)*.001
    self.assertAlmostEqual(math.dist(pos(s-285),pos(s+29)),314.,delta=.35)
 def test_free_run_reaches_distinct_high_speed_classes(self):
  # Authored game corridor and normal public simulator API, no test injector.
  for line,min_speed in [(21,230.),(22,330.)]:
   q(230,line);self.assertTrue(q(2,0));q(8,0);q(5);q(4,0);q(3,8);peak=0.
   for sec in range(1200):
    q(1,60);v=q(102,0)*.001;peak=max(peak,v)
    if q(115,0)*.001<v*v/.85+600 or q(118,0)*.001+1.<v:
     q(3,0);q(4,5);break
    self.assertEqual(q(126,0),0)
   self.assertGreater(peak*3.6,min_speed);self.assertEqual((q(24),q(37)),(0,0));print('EXPANSION9_NATIVE_FREE',line,round(peak*3.6,2),round(q(114,0)*.000001,3),sec+1)
 def test_full_timetable_roundtrips(self):
  rows=[]
  for line in (21,22):
   q(230,line);st=q(234)//2;seen=[];peak=0;prev=q(114,0);outward=None
   for sec in range(6000):
    q(1,60);dist=q(114,0);peak=max(peak,q(102,0));self.assertTrue(0<=dist-prev<110000);prev=dist
    if q(111,0) and q(109,0) and q(113,0)>=0:
     p=q(113,0)
     if not seen or seen[-1]!=p:
      seen.append(p)
      if p==st-1:outward=sec+1
    if len(seen)>=2*st:break
   self.assertEqual(seen,list(range(1,2*st))+[0]);self.assertEqual((q(24),q(37),sum(q(116,i) for i in range(3))),(0,0,0));self.assertGreater(q(220),0);self.assertGreater(peak*.0036,200.)
   rows.append({'line':line,'outward_sim_s':outward,'roundtrip_sim_s':sec+1,'travel_km':round(q(114,0)*.000001,3),'max_ai_kmh':round(peak*.0036,2),'passenger_arrivals':q(220),'stops':len(seen)})
  print('EXPANSION9_NATIVE_ROUNDTRIPS',json.dumps(rows))
