import sys,json,pathlib
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection');sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
out=[]
for edition in ['el1','el2']:
 r=Abilities(edition);side,creature=r.prepare('WLIF','plain');c=r.c
 for caster,code,target in [(0,'REDR',[creature]),(1,'MNTH',[])]:
  c.add_card(caster,code);assert r.cast(caster,code,target)
 c.creature(creature,damage=9);c.hero(0,mana=30,health=20);c.hero(1,mana=30,health=20);c.set_phase(2,0)
 before=r.snapshot();ok=r.use(0,creature,0,[1]);after=r.snapshot();out.append(dict(edition=edition,accepted=ok,before=before,after=after))
 print(edition,ok,after,flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/wlif-order-original.json').write_text(json.dumps(out,indent=2))
