import json
import sys
from pathlib import Path
sys.dont_write_bytecode = True
ROOT = "/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection"
sys.path[:0] = [ROOT, ROOT + "/oracle-env/lib/python3.12/site-packages"]
from verify_native_spec_casts import SpecCasts, FIELDS

r = SpecCasts("el1")
r.spec_code = "ETEN"
r.board("plain")
c = r.c
c.w.put(c.heroes[0] + FIELDS["el1"]["luck"], 3)
c.hero(0, health=20, mana=50)
c.add_card(0, "ENVM")
assert r.cast(0, "ENVM", [0])
ench = next(e for holder, code, e in r.enchantments() if holder == 0 and code == "ENVM")
c.add_card(0, "PRFY")
assert r.cast(0, "PRFY", [c.w.sget(ench + 4)])
hand = [c.w.code(row + 4) for row in r.lst(c.heroes[0], c.spec["hand"])]
result = {"edition": "el1", "case": "ETEN self-cast ENVM caster identity", "hand": hand, "expected": ["ENVM"], "state": r.snapshot()}
print(json.dumps(result), flush=True)
Path("/mnt/c/projects/Demiurges/build/audit-full/native-model/original-owner.json").write_text(json.dumps(result, indent=2) + "\n")
