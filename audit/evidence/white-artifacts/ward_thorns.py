import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_creature_abilities import Abilities
for thorns in [False,True]:
 for direction in ['manifest','dissipate']:
  p=Abilities('el2');side,i=p.prepare('OUS1','plain');c=p.c
  if direction=='dissipate':assert p.use(0,i,101,[2])
  if thorns:c.add_card(0,'MNTH');assert p.cast(0,'MNTH',[])
  c.add_card(0,'PRWR');assert p.cast(0,'PRWR',[0])
  c.hero(0,mana=30,health=20)
  ok=p.use(0,i,101,[2]) if direction=='manifest' else p.use(0,i,100,[])
  print(json.dumps({'thorns':thorns,'direction':direction,'accepted':ok,'after':p.snapshot()}),flush=True)
