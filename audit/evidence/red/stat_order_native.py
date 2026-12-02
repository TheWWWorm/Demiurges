import sys,json,pathlib
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection');sys.path.insert(0,str(root))
from verify_native_spell_casts import Casts
out=[]
orders=[['ALST','DELS'],['DELS','ALST'],['LSST','ALST','DELS'],['DELS','ALST','LSST'],['DELS','DELS','ALST']]
for edition in ['el1','el2']:
 for order in orders:
  r=Casts(edition);r.board('plain');c=r.c;c.hero(0,mana=100)
  for code in order:c.add_card(0,code);assert r.cast(0,code,[2])
  after=r.snapshot();out.append(dict(edition=edition,order=order,after=after));print(edition,order,after['army'][0],flush=True)
pathlib.Path('/mnt/c/projects/Demiurges/audit/evidence/red/stat-order-original.json').write_text(json.dumps(out,indent=2))
