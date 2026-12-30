import ctypes, pathlib, unittest
P=pathlib.Path(__file__).resolve().parents[1]
f=ctypes.CDLL(str(P/'game/bin/libmainlines.so')).cage_evaluate;f.argtypes=[ctypes.c_int64,ctypes.c_int64];f.restype=ctypes.c_int64
def q(op,arg=0):return f(op,arg)
def dump():return [q(201,i) for i in range(q(200))]
def load(v):
 if not q(202,len(v)):return False
 return all(q(203,(i<<32)|x) for i,x in enumerate(v)) and bool(q(204))
class Service(unittest.TestCase):
 def setUp(self):q(0)
 def test_invalid_is_atomic(self):
  q(1,171);a=dump();self.assertFalse(load(a[:-1]));self.assertFalse(load([0]+a[1:]));self.assertEqual(dump(),a)
 def test_seed_and_repeatability(self):
  for wet in (0,1,2):
   for mask in (3,5,6,7):
    q(0);q(215,651);q(210,2);q(211,mask);q(6,wet);q(1,2837);a=dump();q(1,5678);after=dump();self.assertTrue(load(a));q(1,5678);self.assertEqual(dump(),after)
 def test_demand_conservation(self):
  for demand in (0,1,2):
   q(0);q(210,demand)
   for i in range(13):
    q(1,6000);self.assertEqual(q(221),q(220)+sum(q(218,k)+q(219,k) for k in range(3)));self.assertEqual(q(218,1),0)
   self.assertEqual(q(221)>0,bool(demand));self.assertEqual(q(220)>0,bool(demand))
 def test_actual_stop_plan(self):
  for mask in (3,5,6,7):
   q(0);self.assertEqual(q(211,mask),1);seen=set()
   for _ in range(450):
    q(1,120)
    if q(109,0)>0 and q(111,0):seen.add(q(113,0))
   self.assertEqual(seen,{k for k in range(3) if mask&(1<<k)});self.assertEqual(q(116,0),0)
 def test_physical_formation(self):
  for n in (0,2,5,9):
   q(0);self.assertEqual(q(227,n),1);self.assertEqual(q(214,60),1);self.assertEqual(q(30,1),2+n);self.assertEqual(q(122,1),40000+14600*n);self.assertEqual(q(154,1),288000+n*(8400+566*60));self.assertEqual(q(227,10),0)
   q(1,80);b=dump();self.assertEqual(q(227,0),0);q(0);self.assertTrue(load(b));self.assertEqual(q(228),n)
 def test_guest_authority(self):
  q(2,0);self.assertFalse(q(225,0));self.assertTrue(q(225,1));self.assertFalse(q(2,1))
  self.assertFalse(q(226,7<<16));self.assertTrue(q(226,4<<16));self.assertTrue(q(226,(3<<16)|8))
  q(1,4800);self.assertGreater(q(114,1),1500);self.assertGreater(q(114,2),1500);self.assertEqual(q(21),0);self.assertEqual(q(106,2),1);self.assertTrue(q(225,-1));self.assertEqual(q(106,1),1)
