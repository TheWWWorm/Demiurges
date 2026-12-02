import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
for ed in ['el1','el2']:
 r=Abilities(ed)
 for code in ['TIWK','BEQN','GRFG']:
  r.board('plain');t=r.c.summon(0,code);r.c.add_card(0,'TRAD');ok=r.cast(0,'TRAD',[t,t]);print(json.dumps({'ed':ed,'case':'TRAD_SELF_AURA','code':code,'accepted':ok,'after':r.snapshot()}),flush=True)
