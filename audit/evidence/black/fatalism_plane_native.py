import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_hero_abilities import Heroes
out=[]
for card in ['SMVL','BGVL']:
 r=Heroes('el2');r.board('plain');c=r.c;a=c.summon(0,card);b=c.summon(0,'SMFX');c.creature(a,sick=0);c.creature(b,sick=0)
 c.add_card(0,'OEXC');assert r.cast(0,'OEXC',[])
 ability=r.hero_abilities(0)[0];before=r.snapshot();ok=r.use(0,ability['position'],[b,a]);assert ok
 transferred=r.snapshot();assert c.execute(c.command('NextPhase',0))
 row=dict(edition='el2',card=card,before=before,ability=ability,accepted=ok,transferred=transferred,after=r.snapshot());out.append(row);print(json.dumps(row),flush=True)
 Path(__file__).with_name('fatalism-plane-native.json').write_text(json.dumps(out,indent=2))
