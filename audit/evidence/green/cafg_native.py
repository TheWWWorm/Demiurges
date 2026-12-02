import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
for ed in ['el1','el2']:
 r=Abilities(ed);r.board('plain');t=r.c.summon(0,'CAFG')
 for card in ['BLSS','PALN']:
  r.c.add_card(0,card);assert r.cast(0,card,[t])
 a=r.abilities(r.c.objects()[t])[0];before=r.snapshot();ok=r.use(0,t,a['id'],[t]);print(json.dumps({'ed':ed,'case':'CAFG_SELF_PAIN','accepted':ok,'ability':a,'before':before,'after':r.snapshot()}),flush=True)
