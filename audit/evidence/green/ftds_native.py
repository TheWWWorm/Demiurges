import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
r=Abilities('el1')
for origin in [0,1]:
 r.board('plain');t=r.c.summon(origin,'TNSA');r.c.set_phase(2,0)
 r.c.add_card(0,'FTDS');assert r.cast(0,'FTDS',[])
 r.c.set_phase(2,1-origin);r.c.add_card(1-origin,'CHCM');assert r.cast(1-origin,'CHCM',[t]);r.c.set_phase(2,0)
 r.c.add_card(0,'ZAPP');ok=r.cast(0,'ZAPP',[t])
 print(json.dumps({'ed':'el1','origin':origin,'current':1-origin,'accepted':ok,'after':r.snapshot()}),flush=True)
