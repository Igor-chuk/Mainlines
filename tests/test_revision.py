"""Focused reproduction scenarios. Fixture injection is compiled into a standalone test-only library."""
import ctypes,math,os,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Physics(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
    cls.tmp=tempfile.TemporaryDirectory()
    target=Path(cls.tmp.name)/"test.so"
    subprocess.run([os.environ.get('CXX','c++'),'-O2','-std=c++17','-DMAINLINES_TESTS','-shared','-fPIC',str(ROOT/'native/core.cpp'),'-o',str(target)],check=True)
    cls.lib=ctypes.CDLL(str(target))
    native=cls.lib.cage_evaluate
    native.argtypes=[ctypes.c_int64,ctypes.c_int64];native.restype=ctypes.c_int64
    cls.f=staticmethod(lambda op,arg=0:native(op,arg))
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def init(self,s,v,notch=0):
    self.f(900,s);self.f(901,round(v*1000));self.f(3,notch)
 def histories(self,s,v,notch):
    self.init(s,v,notch)
    curve=[]
    for j in range(10):
        self.f(1,60);curve.append(self.f(102)/1000)
    return curve
 def test_davis_and_curves(self):
    for v in (10,20,30):
        straight=self.histories(450,v,0)
        curved=self.histories(1600,v,0)
        self.assertTrue(all(b<a for a,b in zip([v]+straight,straight)))
        self.assertLess(curved[-1],straight[-1]-.12)
        self.assertLess(straight[-1],v-.25)
        print('COAST',v,straight[-1],curved[-1])
    self.assertGreater(self.histories(450,30,0)[0]-self.histories(450,30,0)[-1],
                        self.histories(450,10,0)[0]-self.histories(450,10,0)[-1])
 def test_notch_one(self):
    for s in (450,1600):
        for v in (20,30):
            c=self.histories(s,v,0)
            n=self.histories(s,v,1)
            self.assertLess(c[-1],n[-1])
            self.assertLess(n[-1],v-.35)
            print('NOTCH1',s,v,n[-1])
    self.init(450,1.,1);self.f(1,60)
    # Low notch provides a real nonnegative motor force; downhill can accelerate on coast.
    self.assertGreaterEqual(self.f(102),980)
 def test_bank_suspension_ramp(self):
    self.init(1360,20)
    last=(0.,0.);peak=0.
    for _ in range(600):
        self.f(1,1);s=self.f(100)/1000-11
        cant=self.f(18,round(s*1000)*2)/1e6
        dyn=self.f(130)/1e6
        self.assertLess(abs(cant-last[0]),.002)
        self.assertLess(abs(dyn-last[1]),.0015)
        self.assertLess(abs(cant+dyn),.145);peak=max(peak,cant+dyn)
        last=(cant,dyn)
    self.assertGreater(peak,.04)
    vals=[]
    for v in (10,20,30):
        self.init(1600,v);self.f(1,600)
        vals.append(self.f(130)/1e6)
    self.assertGreater(vals[0],vals[1]);self.assertGreater(vals[1],vals[2])
    print("SUSPENSION",vals)
 def test_overrun_state(self):
    self.init(267,11);self.f(902,501)
    for i in range(1000):
        old=self.f(102)
        self.f(1,1)
        if self.f(126)==1:
            self.assertGreater(self.f(102),10000)
            self.assertLess(old-self.f(102),80);break
    else:self.fail('passed without trip')
    self.assertEqual(self.f(9),0);self.assertEqual(self.f(3,8),0)
    t0=self.f(20);old=self.f(102)
    for _ in range(1800):
        self.f(1,1);now=self.f(102)
        self.assertLessEqual(old-now,35,'impossible instantaneous braking')
        self.assertLessEqual(now,old+1)
        old=now
        if self.f(126)==2:break
    else:self.fail('failed to stop')
    self.assertEqual(self.f(102),0);distance=self.f(127)/1000
    self.assertTrue(25<distance<48,distance)
    self.assertGreater((self.f(20)-t0)/60,4)
    self.assertEqual(self.f(3,8),0);self.assertEqual(self.f(4,0),0)
    self.assertEqual(self.f(9),1)
    self.assertEqual(self.f(4,0),1);self.assertEqual(self.f(126),3)
    for n in range(1,6):self.f(4,n)
    self.assertEqual(self.f(126),4)
    for n in range(4,-1,-1):self.f(4,n)
    self.assertEqual(self.f(126),5);self.f(1,600)
    self.assertEqual(self.f(126),5);self.assertEqual(self.f(3,8),0)
    self.f(902,800);self.f(1,600)
    self.assertEqual(self.f(126),0);self.assertEqual(self.f(3,1),1)
    print("RED_STOP",distance)
 def test_platform_overlap_not_marker_score(self):
    for p in (166,174,206):
        self.init(p,0)
        self.assertEqual(self.f(155),0)
        self.assertEqual(self.f(113),0 if p==166 else -1)
        self.assertEqual(self.f(5),1)
        mask=self.f(156)
        for i in range(10):
            x=p-self.f(33,i)/1000
            self.assertEqual(bool(mask&(1<<i)),166-145<=x<=166+29)
        self.assertEqual(self.f(159),54)
        self.f(3,8);self.f(1,54);self.assertEqual(self.f(102),0)
        self.assertEqual(self.f(5),1)
        self.f(1,53);self.assertEqual(self.f(102),0)
        self.assertEqual(self.f(156),0)
    self.init(174,0);self.assertEqual(self.f(5),1);self.f(1,20)
    self.assertEqual(self.f(160),20);self.f(5);self.f(1,5);self.assertEqual(self.f(160),15)
    self.f(5);self.f(1,1);self.assertEqual(self.f(160),16)
    self.init(450,0);self.assertEqual(self.f(5),0)
    self.init(174,1);self.assertEqual(self.f(5),0)
    self.init(1017,0);self.f(907,1);self.assertEqual(self.f(155),1);self.assertEqual(self.f(5),1)
 def stop_profile(self,kind,speed,weather,mass,emergency):
    self.init(450,speed);self.f(904,kind);self.f(906,mass);self.f(6,weather)
    # Keep route free of test collisions throughout the longer braking cases.
    self.f(902,2050)
    if emergency:self.assertEqual(self.f(36),1)
    else:self.f(4,7)
    last=self.f(102);start=self.f(114)
    for n in range(18000):
        self.f(1,1);v=self.f(102)
        self.assertLessEqual(last-v,45)
        self.assertLessEqual(v,last+1)
        if emergency and n<10:
            self.assertEqual(self.f(3,8),0);self.assertEqual(self.f(4,0),0)
        last=v
        if not v:break
    else:self.fail('did not stop')
    dist=(self.f(114)-start)/1000
    return n/60,dist
 def test_emergency_load_weather_profiles(self):
    for kind,mass in ((0,260200),(1,613000)):
      for speed in (10,20,30):
        service=self.stop_profile(kind,speed,0,mass,False)
        fast=self.stop_profile(kind,speed,0,mass,True)
        self.assertTrue(0<fast[0]<service[0] and 0<fast[1]<service[1]*.83,(kind,speed,service,fast))
        print('EMERGENCY',kind,speed,'SERVICE',service,'FAST',fast)
      wet=self.stop_profile(kind,20,1,mass,True);snow=self.stop_profile(kind,20,2,mass,True)
      dry=self.stop_profile(kind,20,0,mass,True)
      self.assertTrue(dry[1]<wet[1]<snow[1])
    light=self.stop_profile(1,20,0,490000,True);heavy=self.stop_profile(1,20,0,790000,True)
    self.assertLess(light[1],heavy[1]);print('LOAD',light,heavy)
 def test_swept_train_contact(self):
    # A true contact fixture, distinct from red signal protection. No actual rail operation.
    for s,lead in ((450,0),(1600,0),(450,3000),(1600,3000)):
        self.init(s,14);self.f(902,s+115);self.f(905,lead)
        previous=[self.f(100,i)/1000 for i in (0,1)]
        hit=False;leader_move=0
        for n in range(1500):
            self.f(1,1);p=[self.f(100,i)/1000 for i in (0,1)]
            step=[p[i]-previous[i] for i in (0,1)]
            self.assertTrue(all(-.002<=d<=.32 for d in step),(n,step))
            self.assertGreaterEqual(p[1]-113-p[0],.175)
            previous=p
            if self.f(37):
                if not hit:
                    hit=True
                    self.assertEqual(self.f(126,0),6);self.assertEqual(self.f(126,1),6)
                    self.assertGreater(self.f(102,0),0);self.assertAlmostEqual(self.f(102,0),self.f(102,1),delta=25)
                leader_move+=step[1]
                if not self.f(102,0) and not self.f(102,1):break
        self.assertTrue(hit);self.assertGreater(leader_move,.25)
        self.assertEqual(self.f(37),1);self.assertEqual(self.f(3,8),0)
        print('CONTACT',s,'initial leader mm/s',lead,'lead moved',round(leader_move,3),'gap',round(previous[1]-113-previous[0],3))
 def test_fixture_not_in_real_binary(self):
    prod=ctypes.CDLL(str(ROOT/'game/bin/libmainlines.so')).cage_evaluate
    prod.argtypes=[ctypes.c_int64,ctypes.c_int64];prod.restype=ctypes.c_int64
    self.assertEqual(prod(900,1),-1)
if __name__=='__main__':unittest.main(verbosity=2)
