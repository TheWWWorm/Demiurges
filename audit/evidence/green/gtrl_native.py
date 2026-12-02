import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_spec_combat import SpecCombat
for ed in ['el1','el2']:
 r=SpecCombat(ed);r.spec_code='GTRL';r.board('plain');c=r.c;i=c.summon(0,'GRTN');c.creature(i,sick=0);c.hero(0,health=20);c.hero(1,health=1);c.set_phase(2,0)
 before=r.snapshot();assert c.execute(c.command('Attack',0,i));assert c.execute(c.command('NextPhase',0));ok=c.execute(c.command('NextPhase',1));print(json.dumps({'edition':ed,'accepted':ok,'before':before,'after':r.snapshot()}),flush=True)
