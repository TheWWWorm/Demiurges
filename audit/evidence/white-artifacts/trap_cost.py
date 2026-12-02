import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
for ward in ['none','LSWR','GSWR']:
 p=Casts('el2');p.board('plain');c=p.c
 if ward!='none':
  c.add_card(0,ward);assert p.cast(0,ward,[1] if ward=='LSWR' else [])
 c.add_card(0,'OST3');assert p.cast(0,'OST3',[])
 c.set_phase(2,1);c.hero(1,mana=30);c.add_card(1,'ZAPP')
 before=p.snapshot();ok=p.cast(1,'ZAPP',[0]);after=p.snapshot()
 print(json.dumps({'ward':ward,'accepted':ok,'mana_before':before['mana'],'mana_after':after['mana'],'jammer':[x for a in after['army'] for x in a if x['card']=='OSJ3']}),flush=True)
