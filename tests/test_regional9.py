"""Civilian fictional national stock dimensional and timetable tests."""
import json,unittest,math
from test_service import q,dump,load
from test_atlas import pos
class Regional9(unittest.TestCase):
 def tearDown(self):q(230,0)
 def test_national_formations_doors_and_legacy_adapters(self):
  for route,kind,n,length,doors,gauge,power in [(2,6,4,75250,8,1435,1),(6,6,4,75250,8,1435,1),(3,7,7,134500,7,1520,2),(4,8,9,227722,16,1520,1)]:
   self.assertTrue(q(230,route));self.assertEqual((q(280),q(281),q(237),q(238),q(240),q(239,kind)),(kind,kind,gauge,power,0,0))
   self.assertEqual(q(107,0),kind);self.assertEqual(q(107,2),kind);self.assertTrue(all(q(241,i) for i in range(3)))
   self.assertEqual(q(30,kind),n);self.assertEqual(sum(q(31,(kind<<4)|j) for j in range(n)),length);self.assertEqual(q(122,0),length)
   self.assertEqual(q(283,kind),doors);self.assertEqual(q(156,0),(1<<doors)-1)
   backs=[q(33,(kind<<8)|j) for j in range(doors)];self.assertEqual(backs,sorted(set(backs)));self.assertLess(backs[-1],length);self.assertGreater(q(282),-400000)
   for other in [6,7,8]:
    if other!=kind:self.assertFalse(q(285,other))
   if route==4:
    self.assertTrue(q(285,0));self.assertEqual(q(107,0),0);self.assertTrue(q(285,8));self.assertEqual(q(107,0),8)
   else:self.assertFalse(q(285,0))
   w=dump();self.assertTrue(load(w));self.assertEqual(dump(),w)
   q(1,120);self.assertFalse(q(285,kind))
   q(230,route|256);self.assertEqual([q(107,i) for i in range(3)],[0,1,0]);self.assertEqual(q(280),0);self.assertFalse(load(w))
 def test_national_roundtrip_real_platforms_and_weather(self):
  result=[]
  for route in [2,3,4,6]:
   q(230,route);k=q(107,0);nst=q(234);seen=[];peak=0;prev=0
   # New trains have authored game forces; ordinary timetable/AI remains real.
   for sec in range(9000):
    q(1,60);dist=q(114,0);self.assertGreaterEqual(dist,prev);self.assertLess(dist-prev,55000);prev=dist;peak=max(peak,q(102,0))
    if q(111,0) and q(109,0) and q(113,0)>=0:
     j=q(113,0)
     if not seen or seen[-1]!=j:seen.append(j)
    if len(seen)>=nst:break
   self.assertEqual(seen,list(range(1,nst))+[0],(route,seen,sec));self.assertEqual((q(24),q(37),sum(q(116,i) for i in range(3))),(0,0,0));self.assertGreater(q(220),0)
   result.append({'route':route,'kind':k,'seconds':sec+1,'travel_km':round(q(114,0)*1.e-6,3),'peak_kmh':round(peak*.0036,2),'passenger_arrivals':q(220),'stops':len(seen)})
  print('REGIONAL9_NATIVE_ROUNDTRIPS',json.dumps(result))
