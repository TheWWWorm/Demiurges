import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
for ed in ['el1','el2']:
 r=Abilities(ed)
 for code,n in [('TNSA',1),('TIWR',1),('TIWR',2)]:
  r.board('plain');t=r.c.summon(0,code)
  for _ in range(n):r.c.add_card(0,'VTLY');assert r.cast(0,'VTLY',[])
  r.c.creature(t,damage=0 if code=='TNSA' else 1);r.c.hero(0,mana=30);r.c.add_card(0,'ZAPP');ok=r.cast(0,'ZAPP',[t]);print(json.dumps({'ed':ed,'case':'VTLY_STACK','code':code,'copies':n,'accepted':ok,'after':r.snapshot()}),flush=True)
