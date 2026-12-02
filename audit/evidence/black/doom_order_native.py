import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spec_combat import SpecCombat
out=[]
for edition in ['el1','el2']:
 for reverse in [False,True]:
  r=SpecCombat(edition);r.spec_code='RWSW';r.spec_side=1;r.board('plain');c=r.c
  a=c.summon(0,'FMFI');b=c.summon(1,'SLWL');e=c.summon(1,'SLWL')
  for i in [a,b,e]:c.creature(i,sick=0)
  c.hero(0,mana=0)
  order=[a,2] if reverse else [2,a]
  for i in order:assert c.execute(c.command('Attack',0,i))
  assert c.execute(c.command('NextPhase',0))
  assert c.execute(c.command('Block',1,b,2));assert c.execute(c.command('Block',1,e,a))
  before=r.snapshot();assert c.execute(c.command('NextPhase',1))
  row=dict(edition=edition,reverse=reverse,attacks=order,before=before,after=r.snapshot());out.append(row);print(json.dumps(row),flush=True)
  Path(__file__).with_name('doom-order-native.json').write_text(json.dumps(out,indent=2))
