import sys,json,pathlib
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection');sys.path.insert(0,str(root))
from verify_native_spec_combat import SpecCombat
out=[]
for edition in ['el1','el2']:
 r=SpecCombat(edition);r.spec_code='RBTD';r.board('plain');c=r.c;i=c.summon(0,'GBAT');c.creature(i,sick=0);c.hero(0,health=20);c.hero(1,health=1);c.set_phase(2,0)
 before=r.snapshot();assert c.execute(c.command('Attack',0,i));assert c.execute(c.command('NextPhase',0));ok=c.execute(c.command('NextPhase',1));after=r.snapshot();out.append({'edition':edition,'accepted':ok,'before':before,'after':after});print(edition,after,flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/rbtd-overkill-original.json').write_text(json.dumps(out,indent=2))
