#!/usr/bin/env python3
"""Actual shipped native kernel via its FFI. No third-party test harness."""
from pathlib import Path
import ctypes, unittest, math
q=ctypes.CDLL(str(Path(__file__).resolve().parents[1]/'game/bin/libmainlines.so')).cage_evaluate
q.argtypes=[ctypes.c_int64,ctypes.c_int64];q.restype=ctypes.c_int64
def f(op,a=0):return q(op,a)
def run(ticks):
    while ticks>0:
        n=min(6000,ticks);f(1,n);ticks-=n
def pos(s,side):
    arg=(round(s*1000)<<1)|side
    return tuple(f(i,arg)/1000 for i in (10,11,12))
def drive(i=0):
    assert f(2,i)==1
    f(8,0)
    if not i and f(105,i):f(5)
    f(4,0);f(3,8)
class Core(unittest.TestCase):
 def setUp(self):f(0)
 def test_nodes(self):
    self.assertEqual(f(17),32);self.assertEqual(f(14),4433628)
    self.assertLess(math.dist(pos(0,0),pos(f(14)/1000,0)),.005)
    for t in range(0,4432,19):
        for side in (0,1):self.assertTrue(.98<math.dist(pos(t,side),pos(t+1,side))<1.014)
 def test_branch(self):
    split=4*f(16)/1000;merge=9*f(16)/1000
    for s in (0,split-.1,merge+.1):self.assertLess(math.dist(pos(s,0),pos(s,1)),.002)
    self.assertAlmostEqual(math.dist(pos((split+merge)/2,0),pos((split+merge)/2,1)),8.,places=2)
 def test_stopped_boarding_doors(self):
    self.assertEqual(f(2,0),1);f(3,8);f(4,0);run(600)
    self.assertEqual(f(114,0),0);self.assertEqual(f(105,0),1)
    f(5);run(350);self.assertGreater(f(102,0),2000)
    self.assertEqual(f(5),0);self.assertEqual(f(2,2),0)
 def test_weather_braking(self):
    def distance(weather):
        f(0);drive();run(600);f(6,weather);f(3,0);f(4,7)
        start=f(114,0)
        for t in range(6000):
            f(1,1)
            if f(102,0)==0:break
        else:self.fail('did not stop')
        return (f(114,0)-start)/1000
    dry=distance(0);wet=distance(1);snow=distance(2)
    self.assertTrue(0<dry<wet<snow, str((dry,wet,snow)))
 def test_truck_mass(self):
    drive(0);run(300);v=f(102,0);f(0);drive(1);run(300)
    self.assertTrue(0<f(102,1)<v,(f(102,1),v))
    self.assertTrue(f(154,1)>f(154,0))
    self.assertEqual(f(122,0),126462);self.assertEqual(f(122,1),113000)
 def test_ai_full_loops(self):
    for w in (0,1,2):
        f(0);f(6,w);run(60*60*25)
        self.assertEqual(f(24),0,'conflicting blocks')
        for i in range(3):
            self.assertGreaterEqual(f(117,i),2)
            self.assertEqual(f(109,i),0) if i==1 else self.assertGreaterEqual(f(109,i),6)
            self.assertEqual(f(116,i),0,(w,i,'missed scheduled stop'))
            self.assertGreater(f(123,i),0)
 def test_repeatability(self):
    def snapshot(chunks):
        f(0);f(6,1)
        for n in chunks:run(n)
        return tuple(f(op,i)for i in range(3) for op in (100,102,108,109,114,117,123))
    self.assertEqual(snapshot([72000]),snapshot([3,91,468,1440,69998]))
 def test_stationary_obstruction(self):
    f(2,0);run(300*60)
    self.assertEqual(f(114,0),0)
    self.assertEqual(f(24),0)
    self.assertTrue(any(f(102,i)<50 and f(115,i)<10000 for i in (1,2)))
 def test_freight_siding(self):
    drive(0);f(7,1);seen=False;rejected=False
    for n in range(21000):
        f(1,1);s=f(100,0)/1000
        if not f(27):rejected |= f(7,0)==0
        if 575<s<620:seen=True;self.assertEqual(f(110,0),1);break
    self.assertTrue(seen);self.assertTrue(rejected)
 def test_shortest_continuous_delta(self):
    f(0);last=[f(100,i)/1000 for i in range(3)]
    loop=f(14)/1000
    for _ in range(20000):
        f(1,1)
        for i in range(3):
            s=f(100,i)/1000
            self.assertLess((s-last[i])%loop,.72)
            self.assertAlmostEqual(f(101,i)/1000,last[i],places=3);last[i]=s
 def test_free_authority_return(self):
    f(2,1);f(8,0);self.assertEqual(f(120,1),0)
    f(2,-1);self.assertEqual(f(120,1),0);self.assertEqual(f(21),-1)
 def test_trip_inputs(self):
    f(2,0);f(3,299);f(4,-800)
    self.assertEqual(f(103,0),8);self.assertEqual(f(104,0),0)
    self.assertEqual(f(2,8),0);self.assertEqual(f(5),1)
if __name__=='__main__':unittest.main(verbosity=2)
