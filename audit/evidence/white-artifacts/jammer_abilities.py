import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_creature_abilities import Abilities
for token in ['OSJ1','OSJ2','OSJ3']:
 for action in ['cryptic','courtesy','dissipate']:
  p=Abilities('el2');p.board('plain');c,w=p.c,p.c.w
  c.add_card(0,'OST'+token[-1]);assert p.cast(0,'OST'+token[-1],[])
  side=1 if token=='OSJ3' else 0
  c.set_phase(2,side);c.add_card(side,'ZAPP');assert p.cast(side,'ZAPP',[1])
  ids=[x['id'] for army in p.snapshot()['army'] for x in army if x['card']==token]
  if not ids:raise RuntimeError('No legal jammer spawned')
  i=ids[0];c.set_phase(2,0);c.creature(i,sick=0,tapped=0);c.hero(0,mana=30)
  abilities=p.abilities(c.objects()[i]);own={a['class'].split('@')[0]:a for a in abilities}
  if token=='OSJ1': assert p.use(0,i,own['OuterplanarAbility']['id'],[])
  c.add_card(0,'ZAPP')
  if action=='dissipate':
   assert p.use(0,i,own['SpellTriggerCreatureAbility']['id'],[])
   c.creature(i,tapped=0)
  if action=='courtesy':c.creature(i,tapped=0)
  key={'cryptic':'SpellTriggerCreatureAbility','courtesy':'LastServiceAbility','dissipate':'OuterplanarAbility'}[action]
  before=p.snapshot();accepted=p.use(0,i,own[key]['id'],[])
  print(json.dumps({'card':token,'ability':action,'id':i,'accepted':accepted,'before':before,'after':p.snapshot(),'plane':bool(w.get(w.get(c.objects()[i]+4)+0x2c)) if c.objects()[i] else None}),flush=True)
