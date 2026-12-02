import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
 for after in [False,True]:
  r=Casts(edition);r.board('plain');c=r.c;c.set_phase(2,1);c.add_card(1,'DNFR');assert r.cast(1,'DNFR',[]);c.set_phase(2,0)
  i=c.summon(0,'GBAT');c.creature(i,sick=0)
  if after:assert c.execute(c.command('Attack',0,i))
  for _ in range(2):c.add_card(0,'FAIL');assert r.cast(0,'FAIL',[i])
  declare=None if after else c.execute(c.command('Attack',0,i))
  before=r.snapshot();assigned=c.w.get(c.objects()[i]+0x24)
  assert c.execute(c.command('NextPhase',0))
  if c.w.get(c.state+c.spec['phase'])==3:assert c.execute(c.command('NextPhase',1))
  row=dict(edition=edition,after_declaration=after,declare=declare,assigned=assigned,before=before,after=r.snapshot());out.append(row);print(json.dumps(row),flush=True)
  Path(__file__).with_name('forest-native.json').write_text(json.dumps(out,indent=2))
