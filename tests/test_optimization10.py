"""Exact immutable-pose cache and actual native thread CPU receipt."""
import random,unittest,time
from test_service import q,dump
class Optimization10(unittest.TestCase):
 def tearDown(self):q(287,0);q(230,0)
 def test_exact_pose_components_and_invalidation(self):
  rng=random.Random(82615);maps=[0,1,2,3,4,5,6,7,17,18,19,20,21,22]
  last=(123456<<1)|1
  for route in maps:
   self.assertTrue(q(230,route));q(287,0)
   points=[0,1,last,(q(14)-1)<<1]+[((rng.randrange(-q(14),q(14)*2))<<1)|rng.randrange(2) for _ in range(1250)]
   expected=[tuple(q(op,x) for op in range(10,14)) for x in points]
   self.assertTrue(q(287,1));self.assertEqual(q(287,-1),1)
   self.assertEqual(tuple(q(op,last) for op in range(10,14)),expected[2])
   self.assertEqual([tuple(q(op,x) for op in range(10,14)) for x in points],expected)
   rng.shuffle(points)
   q(287,0);expected=[tuple(q(op,x) for op in (13,11,10,12)) for x in points]
   q(287,1);self.assertEqual([tuple(q(op,x) for op in (13,11,10,12)) for x in points],expected)
  # The same exact key must never survive a route replacement.
  q(230,17);q(287,1);p=tuple(q(op,last) for op in range(10,14))
  q(230,22);actual=tuple(q(op,last) for op in range(10,14));q(287,0)
  self.assertNotEqual(p,actual);self.assertEqual(actual,tuple(q(op,last) for op in range(10,14)))
 def test_simulation_state_unchanged(self):
  for route in (0,2,3,4,17,21,22):
   states=[]
   for enabled in (0,1):
    q(230,route);q(287,enabled)
    for _ in range(12):
     q(1,600)
     for i in range(3):
      at=q(100,i)<<1
      for k in range(10,14):q(k,at)
    states.append(dump())
   self.assertEqual(*states)
 def test_native_clock(self):
  a=q(286);self.assertGreaterEqual(a,0);t=time.thread_time_ns()
  q(230,17)
  for j in range(10000):q(10,j*782)
  spent=(time.thread_time_ns()-t)//1000;delta=q(286)-a
  self.assertGreater(delta,0);self.assertGreater(spent,0);self.assertLess(abs(delta-spent),max(30000,spent//2))
