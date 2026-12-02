import sys, json, pathlib
root = pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
sys.path.insert(0, str(root))
from verify_native_spell_casts import Casts
out = []
for edition, route in [('el1','UNSM'), ('el2','UNSM'), ('el1','GRUN'), ('el2','GRUN')]:
    r = Casts(edition); r.board('plain'); c = r.c
    target = c.summon(0, 'WKHR')
    c.hero(0, mana=30, health=20); c.set_phase(2, 0)
    c.add_card(0, route)
    before = r.snapshot(); accepted = r.cast(0, route, [target] if route=='UNSM' else []); after = r.snapshot()
    out.append(dict(edition=edition, route=route, accepted=accepted, before=before, after=after))
    print(edition, route, accepted, after, flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/horror-unsummon-original.json').write_text(json.dumps(out, indent=2))
