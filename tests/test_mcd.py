import json,pathlib,math,unittest
from test_service import q,dump,load
ROOT=pathlib.Path(__file__).resolve().parents[1]
cat=json.loads((ROOT/'game/data/atlas.json').read_text())
class Diameter(unittest.TestCase):
 def tearDown(self):q(230,0)
 def test_four_services_and_shared_passenger_hubs(self):
  lines={t['map_id']:t for t in cat['lines'] if t.get('diameter')}
  self.assertEqual(set(lines),{17,18,19,20})
  self.assertEqual(set(lines[17]['cities'])&set(lines[20]['cities']),{21,22,23})
  self.assertTrue({29,31,32}.issubset(set(lines[18]['cities'])&set(lines[20]['cities'])))
  self.assertIn(37,set(lines[17]['cities'])&set(lines[19]['cities']))
  for id,line in lines.items():
   self.assertEqual(q(230,id),1);self.assertEqual(q(249),id-16);self.assertEqual(q(253),0)
   self.assertEqual([q(107,i) for i in range(3)],[2]*3);self.assertEqual([q(241,i) for i in range(3)],[1]*3)
   self.assertEqual(q(30,2),6);self.assertEqual(q(122,0),138800)
   self.assertEqual(sum(q(31,32+j) for j in range(6)),138800)
   self.assertEqual([q(156,i) for i in range(3)],[4095]*3)
   ds=[q(33,512+j) for j in range(12)];self.assertEqual(ds,sorted(ds));self.assertLess(ds[-1],145000)
   self.assertEqual(q(33,524),-1);self.assertEqual(q(33,0),9030)
 def test_mcd_door_interlock_mass_and_save_slots(self):
  q(230,17);self.assertTrue(q(2,0));self.assertTrue(q(3,8));self.assertTrue(q(4,0));q(1,120)
  self.assertEqual(q(102,0),0);self.assertTrue(q(105,0));self.assertEqual(q(156,0),4095)
  self.assertTrue(q(5));q(1,27);self.assertEqual(q(102,0),0);self.assertEqual(q(160,0),27)
  q(1,200);self.assertGreater(q(114,0),0);self.assertFalse(q(5));self.assertEqual(q(156,0),0)
  self.assertGreaterEqual(q(154,0),342000);self.assertEqual(q(227,0),0)
  b=dump();q(230,18);self.assertFalse(load(b));q(230,17);self.assertTrue(load(b));self.assertEqual(dump(),b)
 def test_complete_real_round_trips_with_ai(self):
  rows=[]
  for id in range(17,21):
   q(230,id);st=q(234);seen=[];last=0;distance=0;seconds=0
   for j in range(6000):
    q(1,60);seconds+=1;dist=q(114,0);self.assertTrue(0<=dist-distance<55000);distance=dist
    if q(109,0)>last:
     last=q(109,0);seen.append(q(113,0))
    if last>=st:break
   self.assertEqual(seen,list(range(1,st))+[0]);self.assertEqual(q(24)+q(37),0);self.assertEqual([q(116,i) for i in range(3)],[0]*3)
   self.assertEqual(q(221),q(220)+sum(q(218,i) for i in range(3))+sum(q(219,i) for i in range(st)))
   rows.append((id,st,seconds,distance, q(220)))
  print('MCD_NATIVE_ROUNDTRIPS',json.dumps(rows))
