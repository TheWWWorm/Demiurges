import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
out=[]
for parasite_first in [False,True]:
 r=Casts('el2');r.board('plain');c=r.c
 if parasite_first:c.summon(0,'IRMZ')
 c.add_card(0,'ENVM');assert r.cast(0,'ENVM',[0])
 if not parasite_first:c.summon(0,'IRMZ')
 c.add_card(0,'LFGR');assert r.cast(0,'LFGR',[0])
 before=r.snapshot();assert c.execute(c.command('NextPhase',0))
 row=dict(edition='el2',parasite_first=parasite_first,before=before,after=r.snapshot());out.append(row);print(json.dumps(row),flush=True)
 Path(__file__).with_name('parasite-order-native.json').write_text(json.dumps(out,indent=2))
