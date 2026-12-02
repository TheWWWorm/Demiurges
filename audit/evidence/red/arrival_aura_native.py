import sys,json,pathlib
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection');sys.path.insert(0,str(root))
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
 for creature,n in [('ORWR',1),('SLWL',3)]:
  r=Casts(edition);r.board('plain');c=r.c
  for _ in range(n):c.add_card(0,'IMML');assert r.cast(0,'IMML',[])
  c.hero(0,mana=30,health=20);c.set_phase(2,0);c.add_card(0,creature);ok=r.cast(0,creature,[]);after=r.snapshot();out.append(dict(edition=edition,card=creature,immolation_copies=n,accepted=ok,after=after));print(edition,creature,after,flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/arrival-self-aura-original.json').write_text(json.dumps(out,indent=2))
