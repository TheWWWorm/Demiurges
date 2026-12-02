import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts

out=[]
def save(row):
 out.append(row);print(json.dumps(row),flush=True)
 Path(__file__).with_name('timing-native.json').write_text(json.dumps(out,indent=2))
for edition in ['el1','el2']:
 for enfl in [False,True]:
  r=Casts(edition);r.board('plain');c=r.c
  c.spec['commands']['Retreat']=(0x75e6bc,0x10) if edition=='el1' else (0x734fd4,0x18)
  assert c.execute(c.command('Attack',0,2))
  if enfl:
   c.add_card(0,'ENFL');assert r.cast(0,'ENFL',[2])
  before=r.snapshot();ok=c.execute(c.command('Retreat',0,2))
  save(dict(case='retreat',edition=edition,enfl=enfl,before=before,accepted=ok,after=r.snapshot()))
 for card in ['SMVL','BGVL']:
  for enchant in ['', 'SLRP','ENBR','LFGR']:
   if edition=='el1' and enchant in ['ENBR','LFGR']:continue
   r=Casts(edition);r.board('plain');c=r.c;i=c.summon(0,card);c.creature(i,sick=0)
   if enchant:
    c.add_card(0,enchant);assert r.cast(0,enchant,[i])
   before=r.snapshot();assert c.execute(c.command('NextPhase',0))
   save(dict(case='Fatalism',edition=edition,card=card,enchant=enchant,before=before,after=r.snapshot()))
