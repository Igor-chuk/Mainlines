"""Deterministic authoring, no network/in-game synchronous work."""
import json, pathlib
dest=pathlib.Path(__file__).resolve().parents[1]/"game"/"sectors";dest.mkdir(exist_ok=True)
for i in range(32):
    land=("town" if i in (0,1,6,7,8,19,20,21,31) else "yard" if 3<=i<=5 else "forest" if i%7<3 else "field")
    (dest/f"{i:02}.json").write_text(json.dumps(dict(id=i,land=land,seed=3157+4921*i))+"\n")
