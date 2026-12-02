import sys, json, pathlib
root = pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
sys.path.insert(0, str(root))
from verify_native_spell_casts import Casts
out = []
for edition, source, recipient in [('el1','TIQN','TIWR'), ('el2','TIQN','TIWR'), ('el1','TIWK','TIWR'), ('el1','BEQN','BEWR'), ('el2','BEQN','BEWR'), ('el1','GRFG','GIFG'), ('el2','GRFG','GIFG')]:
    for linked in [False, True]:
        r = Casts(edition); r.board('plain'); c = r.c
        victim = 2 if recipient == 'TIWR' else c.summon(0, recipient)
        damage = next(x['toughness'] for x in r.snapshot()['army'][0] if x['id'] == victim)
        target = c.summon(0, source)
        if linked:
            c.add_card(0, 'WTLK'); assert r.cast(0, 'WTLK', [target])
        c.creature(victim, damage=damage)
        c.hero(0, mana=30, health=20); c.set_phase(2, 0)
        c.add_card(0, 'RIFT')
        before = r.snapshot(); accepted = r.cast(0, 'RIFT', [target]); after = r.snapshot()
        out.append(dict(edition=edition, source=source, recipient=recipient, victim=victim, linked=linked, accepted=accepted, before=before, after=after))
        print(edition, source, recipient, linked, accepted, 'survived', any(x['id'] == victim for x in after['army'][0]), flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/aura-revival-original.json').write_text(json.dumps(out, indent=2))
