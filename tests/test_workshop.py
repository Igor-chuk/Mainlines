import math,unittest
from test_service import q,dump,load
def define(slot,cities,legs,bends,gauge=1520,power=1,region=3,install=True):
 if not q(250,len(cities)|((gauge==1520)<<4)|(power<<5)|(region<<8)|(slot<<16)):return False
 for i,city in enumerate(cities):
  length=legs[i-1] if i else 0;bend=bends[i-1] if i else 0
  if not q(251,city|(length<<8)|((bend+512)<<24)):return False
 return bool(q(252,int(install)))
def pt(s):
 return tuple(q(o,round(s*1000)<<1)*.001 for o in (10,12))
class Workshop(unittest.TestCase):
 def setUp(self):q(230,0)
 def tearDown(self):q(230,0)
 def test_edit_changes_physical_length_curvature_and_prevents_wrong_saves(self):
  self.assertTrue(define(0,[9,10,11,12],[2000,2700,3400],[120,-140,40]));self.assertTrue(q(230,9))
  old=q(253);L=q(244)*.001;pr=pt(1220);q(1,1827);snap=dump()
  self.assertFalse(define(0,[9,10,11,12],[2000,2700,3400],[-120,-140,40]),'cannot mutate active train route')
  self.assertEqual(q(253),old);q(230,0)
  self.assertTrue(define(0,[9,10,11,12],[2650,2700,3400],[-120,-140,40]));self.assertTrue(q(230,9))
  self.assertNotEqual(q(253),old);self.assertGreater(q(244)*.001-L,550);self.assertGreater(math.dist(pr,pt(1220)),110);self.assertFalse(load(snap))
  q(230,0);self.assertTrue(define(0,[9,10,11,12],[2000,2700,3400],[120,-140,40]));q(230,9);self.assertTrue(load(snap));self.assertEqual(dump(),snap)
 def test_invalid_non_mutating_and_route_limits(self):
  self.assertTrue(define(1,[3,4,5],[2100,2800],[30,-90],1435,2));q(230,10);old=q(253);q(230,0)
  for cities,legs,bends in [([5],[10],[]),([3,3],[2000],[0]),([3,255],[2000],[0]),([3,4],[100],[0]),([3,4],[2000],[390]),([9,14,4],[3000,3000],[0,0])]:
   self.assertFalse(define(1,cities,legs,bends))
  q(230,10);self.assertEqual(q(253),old);self.assertFalse(q(241,0));q(230,266);self.assertTrue(q(241,0));self.assertEqual(q(237),1435)
 def test_roundtrip_authored_curves_and_platforms(self):
  self.assertTrue(define(2,[9,10,11,12],[2000,2700,3400],[120,-140,40]));q(230,11);n=q(234)
  self.assertEqual(n,8);self.assertEqual([q(235,j) for j in range(n)],[9,10,11,12,12,11,10,9])
  for i in range(n):
   z=q(15,i)*.001
   self.assertAlmostEqual(math.dist(pt(z-135),pt(z+26)),161,delta=.26)
  for t in range(5000):
   q(1,60)
   if q(109,0)>=n:break
  self.assertGreaterEqual(q(109,0),n);self.assertEqual((q(24),q(37),q(116,0)),(0,0,0));self.assertGreater(q(220),0)
