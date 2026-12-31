"""Generate the portable C++ view of the authored atlas manifest; build never fetches a network map."""
import json,pathlib,sys
root=pathlib.Path(__file__).resolve().parents[1]
def generate(d):
 def fmt(row):return '{'+','.join(str(v) for v in row)+'}'
 cities=',\n'.join(fmt([c['lat'],c['lon'],c['region']]) for c in d['cities'])
 routes=',\n'.join('{%d,{%s},{%s},%d,%d,%d}'%(len(t['cities']),','.join(map(str,t['cities'])),','.join(map(str,t['legs_m'])),t['gauge_mm'],t['power'],t['region'])for t in d['lines'])
 return '// Generated from game/data/atlas.json. Do not edit by hand.\nstruct CityNode{double lat,lon;int region;};\nconstexpr CityNode towns[]={\n'+cities+'};\nstruct Corridor{int n,nodes[12],legs[11],gauge,power,region;};\nconstexpr Corridor network[]={\n'+routes+'};\n'
if __name__=='__main__':
 path=root/'native/atlas_catalog.h';src=generate(json.loads((root/'game/data/atlas.json').read_text()))
 if '--check' in sys.argv:assert path.read_text()==src
 else:path.write_text(src)
