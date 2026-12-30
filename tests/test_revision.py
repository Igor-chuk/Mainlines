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
        self.assertLessEqual(old-now,28,'impossible instantaneous braking')
        self.assertLessEqual(now,old+1)
        old=now
        if self.f(126)==2:break
    else:self.fail('failed to stop')
    self.assertEqual(self.f(102),0);distance=self.f(127)/1000
    self.assertTrue(45<distance<100,distance)
    self.assertGreater((self.f(20)-t0)/60,7)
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
 def test_fixture_not_in_real_binary(self):
    prod=ctypes.CDLL(str(ROOT/'game/bin/libmainlines.so')).cage_evaluate
    prod.argtypes=[ctypes.c_int64,ctypes.c_int64];prod.restype=ctypes.c_int64
    self.assertEqual(prod(900,1),-1)
if __name__=='__main__':unittest.main(verbosity=2)
