"""Owner's field regressions; test actual compiled authority, never a parallel sim."""
import ctypes,math,os,pathlib,unittest
lib=ctypes.CDLL(os.environ.get("MAINLINES_TEST_SO",str(pathlib.Path(__file__).resolve().parents[1]/"game/bin/libmainlines.so")))
sample=lib.cage_evaluate;sample.argtypes=[ctypes.c_int64,ctypes.c_int64];sample.restype=ctypes.c_int64
def q(op,arg=0):return sample(op,arg)
def active():return [q(107,i) for i in range(3) if q(241,i)]
def world(op,s,side=False):return q(op,(round(s*1000)<<1)|int(side))
def pos(s,off=0,side=False):
 y=world(13,s,side)*1e-6
 return (world(10,s,side)*.001+math.cos(y)*off,world(12,s,side)*.001+math.sin(y)*off)
class Field(unittest.TestCase):
 def tearDown(self):q(230,0)
 def test_domestic_ai_not_just_player_label(self):
  for route,kind in [(3,7),(4,8),(2,6),(6,6),(17,2),(21,4)]:
   with self.subTest(route=route):
    q(230,route); self.assertEqual(active(),[kind]*3)
 def test_country_change_after_explicit_sandbox(self):
  q(230,258);self.assertEqual(q(240),1)
  q(230,3);self.assertEqual(q(240),0);self.assertEqual(active(),[7]*3)
  self.assertFalse(q(285,6));self.assertEqual(q(235,1),4);self.assertEqual(q(235,2),5)
 def test_freight_omits_passenger_calls_preserves_signals(self):
  q(230,0);self.assertEqual(q(107,1),1);self.assertEqual(q(120,1),0)
  seen=set();stops=0
  for _ in range(750):
   q(1,120);seen.add(q(121,1));stops=max(stops,q(109,1))
  self.assertEqual(stops,0);self.assertGreater(len(seen),8);self.assertGreater(q(109,0),0);self.assertEqual(q(24),0)
 def test_unoccupied_freight_stages_off_the_passenger_platform(self):
  q(230,0);self.assertTrue(q(289,-1));self.assertLess(q(155,1),0)
  self.assertFalse(q(111,1));saved=q(100,1);q(1,600);self.assertGreater(q(100,1),saved)
  q(230,0);origin=q(100,1);self.assertTrue(q(289,1));self.assertEqual(q(100,1),origin)
 def test_driver_handover_does_not_assign_passenger_duty(self):
  q(230,0);self.assertTrue(q(2,1));q(8,1);self.assertTrue(q(2,-1));self.assertEqual(q(120,1),0)
 def test_default_no_foreign_generic_on_nonlocal_connector(self):
  q(230,7);self.assertFalse(active());q(230,8);self.assertEqual(active(),[7]*3)
 def test_opposite_track_and_door_transform(self):
  for route in [2,3,4,8,17,21,22]:
   q(230,route);ns=q(234)
   for k in range(ns//2):
    b=ns-1-k;self.assertEqual(q(235,k),q(235,b))
    for delta in [0,-15,-65,-105]:
     t=q(15,b)*.001+delta;s=q(288,round(t*1000))*.001;self.assertGreater(s,0)
     self.assertLess(abs(q(288,round(s*1000))*.001-t),.006)
     self.assertLess(math.dist(pos(s,26.1),pos(t,-4.1)),.20,(route,k,t))
     self.assertGreater(math.dist(pos(s,26.1-2.175),pos(t)),1.9)
 def test_entire_deck_swept_train_clearance(self):
  # All built-in atlas station deck edges, sampled every two metres (actual
  # running lines, their siding geometry and the individual return ranges).
  count=0;worst=100.
  for route in [2,3,4,5,6,7,8,17,18,19,20,21,22]:
   q(230,route)
   for k in range(q(234)//2):
    owner=q(15,k)*.001;b=q(234)-1-k;ret=q(15,b)*.001
    for deck in ([-4.1,12.1,26.1] if k==q(243) else [-4.1,26.1]):
     tail=q(282)*.001
     start,end=(q(288,round((ret+29)*1000))*.001,q(288,round((ret+tail)*1000))*.001) if deck>20 else (owner+tail,owner+29)
     self.assertGreater(end,start)
     for ss in range(math.floor(start),math.ceil(end)+1,2):
      mate=q(288,ss*1000)*.001
      self.assertGreater(mate,0)
      for dx in [-2.175,2.175]:
       edge=pos(ss,deck+dx)
       near=min(math.dist(edge,p) for p in (pos(ss),pos(ss,side=True),pos(mate)))
       worst=min(worst,near);count+=1
       self.assertGreater(near,1.82,(route,k,deck,ss,near))
  print("Shared station deck vs. virtual centreline:",count,"samples; minimum",round(worst,3),"m")
if __name__=="__main__":unittest.main()
