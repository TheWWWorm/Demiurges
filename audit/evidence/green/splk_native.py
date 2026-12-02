import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_hero_abilities import Heroes
for ed in ['el1','el2']:
 r=Heroes(ed);r.prepare('SPLK','plain')
 for code,n in [('SPWB',3),('MNTH',5 if ed=='el1' else 3)]:
  for i in range(n):r.c.add_card(0,code);assert r.cast(0,code,[])
 r.c.hero(0,health=3 if ed=='el1' else 5,mana=30)
 ok=r.use(0,0,[2]);print(json.dumps({'ed':ed,'case':'SPLK_ORDER','accepted':ok,'after':r.snapshot()}),flush=True)
