import sys,json,pathlib
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection');sys.path.insert(0,str(root))
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
 r=Casts(edition);r.board('plain');c=r.c;i=c.summon(0,'WLIF')
 for caster,code,target in [(0,'REDR',[i]),(1,'MNTH',[])]:
  c.add_card(caster,code);assert r.cast(caster,code,target)
 c.hero(0,mana=30,health=20);c.hero(1,mana=30,health=20);c.set_phase(2,0);c.add_card(0,'DSIG');before=r.snapshot();ok=r.cast(0,'DSIG',[i]);after=r.snapshot();out.append(dict(edition=edition,accepted=ok,before=before,after=after));print(edition,ok,after,flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/dsig-payment-original.json').write_text(json.dumps(out,indent=2))
