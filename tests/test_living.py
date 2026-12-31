import unittest
from test_service import q,dump,load
class Living(unittest.TestCase):
 def setUp(self):q(230,0)
 def tearDown(self):q(230,0)
 def test_surface_memory_and_type_specific_physics(self):
  q(254,1);q(6,1);self.assertEqual(q(255),760)
  q(1,60);q(6,0)
  self.assertEqual(q(255),760)
  q(1,600);self.assertTrue(760<q(255)<815)
  before=q(255);q(6,2);self.assertEqual(q(255),before);q(1,1200)
  self.assertGreater(q(257),500);self.assertLess(q(255),before)
 def test_deterministic_weather_and_actual_delay(self):
  q(215,237);q(254,3)
  s=dump();weather=set();events=set();counts=[]
  for _ in range(600):
   q(1,60)
   weather.add(q(22));events.add(q(258))
   if q(271):counts.append(q(270))
  after=dump()
  self.assertEqual(weather,{0,1,2});self.assertTrue({1,2}.issubset(events))
  self.assertTrue(counts,"dispatch actually extended a stop")
  self.assertEqual((q(24),q(37)),(0,0))
  self.assertTrue(load(s));[q(1,60) for _ in range(600)];self.assertEqual(dump(),after)
  q(230,0);q(215,982);q(254,3);[q(1,60) for _ in range(600)];self.assertNotEqual(dump(),after)
 def test_old_static_save_migrates_exact_geometry(self):
  q(6,1);q(1,1850);s=dump();v2=s[:-26];v2[1]=2
  q(1,70);self.assertTrue(load(v2));self.assertEqual(dump()[:-26][2:],v2[2:]);self.assertEqual(q(255),760)
  self.assertFalse(load(v2[:-1]))
 def test_complete_real_freight_work_and_mid_transfer_save(self):
  q(214,80);self.assertTrue(q(260,1));self.assertTrue(q(2,1))
  empty=330000;full=556400
  self.assertEqual(q(154,1),empty);self.assertTrue(q(262,1))
  self.assertFalse(q(3,8));s=q(100,1);q(1,360)
  self.assertEqual(q(100,1),s);self.assertEqual(q(102,1),0)
  self.assertTrue(empty<q(154,1)<full)
  snap=dump();q(1,6000);self.assertEqual(q(154,1),full);self.assertEqual(q(263),2)
  self.assertTrue(load(snap));q(1,6000);self.assertEqual(q(154,1),full)
  self.assertFalse(q(262,1),"cannot unload at origin")
  self.assertTrue(q(2,-1))
  for j in range(1800):
   q(1,15)
   if q(113,1)==q(265) and q(111,1) and q(102,1)==0:break
  self.assertEqual(q(113,1),q(265));self.assertGreater(q(114,1),1000000)
  self.assertTrue(q(2,1));self.assertTrue(q(262,1));q(1,1600)
  self.assertEqual(q(263),3);self.assertEqual(q(272),2);self.assertEqual(q(154,1),empty);self.assertEqual((q(24),q(37)),(0,0))
