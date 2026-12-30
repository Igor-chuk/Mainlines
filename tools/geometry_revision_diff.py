#!/usr/bin/env python3
"""Check that a visual revision leaves accepted shapes and vehicle interfaces intact.

Run --geometry-inspect --review-normals in each separately preserved game version.
Pass their two audit folders; the candidate's geometry changes are explicitly
allowlisted below. This is a preservation contract, not visual acceptance.
"""
import argparse,hashlib,json
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__);p.add_argument("base",type=Path);p.add_argument("candidate",type=Path);p.add_argument("--json",type=Path);p.add_argument("--scope",choices=["023","024"],default="023");args=p.parse_args()
a,b=args.base,args.candidate
ma,mb=(json.loads((x/"manifest.json").read_text()) for x in (a,b))
checks=[]
def verify(name,cond,**detail):
 checks.append(dict(name=name,ok=bool(cond),**detail))
def digest(path):
 h=hashlib.sha256()
 with path.open("rb")as f:
  for chunk in iter(lambda:f.read(1024*1024),b""):h.update(chunk)
 return h.hexdigest()
verify("same set of mesh interfaces",set(ma["models"])==set(mb["models"]))
verify("door leaves keep outward-facing coordinate convention",ma.get("door_outboard_x")==mb.get("door_outboard_x")==True)
for j in range(len(ma["trains"])):
 for key in ["lengths","backs","doors","bogie_offsets","bogies"]:
  verify(f"formation {j} {key} unchanged",ma["trains"][j][key]==mb["trains"][j][key])
allowed={k for k in ma["models"] if k.startswith("ES2G_") or k in ("leaf","leaf_glass","bogie_emu","2TE25KM_section_interior")}
if args.scope=="024":
 # Narrow refinement: even the intermediate outer body, doors and all
 # bogie meshes must be retained. Only the head light block and genuinely
 # revised interior surfaces / transparent partitions may change.
 allowed={k for k in ma["models"] if k.startswith("ES2G_") and (k.endswith("_interior") or k.endswith("_glass"))}
 allowed.update(("ES2G_head","2TE25KM_section_interior"))

for name in sorted(set(ma["models"])&set(mb["models"])-allowed):
 for ext in (".raw",".normals"):
  x,y=a/(name+ext),b/(name+ext)
  if not x.is_file() or not y.is_file(): verify(name+ext+" exists",False);continue
  old,new=digest(x),digest(y);verify(name+ext+" byte-identical",old==new,base_sha256=old,current_sha256=new)
verify("at least one ES2G body changed",digest(a/"ES2G_head.raw")!=digest(b/"ES2G_head.raw"))
verify("2TE25KM cab object changed",digest(a/"2TE25KM_section_interior.raw")!=digest(b/"2TE25KM_section_interior.raw"))
if args.scope=="024":
 for k in ("ES2G_head_interior","ES2G_middle_interior","ES2G_panto_interior"):verify(k+" revised",digest(a/(k+".raw"))!=digest(b/(k+".raw")))
r={"passed":sum(v["ok"]for v in checks),"total":len(checks),"checks":checks,"scope":"mesh/interface preservation only; not visual or physical FPS acceptance","revision_scope":args.scope}
if args.json:args.json.write_text(json.dumps(r,indent=2,ensure_ascii=False)+"\n")
print("VEHICLE_REVISION_PRESERVATION",r["passed"],"/",r["total"])
for c in checks:
 if not c["ok"]:print("FAILED",c["name"])
raise SystemExit(0 if r["passed"]==r["total"] else 2)
