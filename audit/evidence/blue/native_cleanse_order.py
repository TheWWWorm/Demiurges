import json,sys
from pathlib import Path
sys.dont_write_bytecode=True
import os
ROOT=Path(__file__).resolve().parents[3]
SRC=Path(os.environ.get('ETHERLORDS_INSPECTION',r'\\wsl.localhost\Ubuntu\mnt\wsl\PHYSICALDRIVE0p2\home\llm2x\Documents\etherlords\inspection'))
OUTPUT=ROOT/'build/audit-full/blue'
OUTPUT.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(ROOT/'build/audit-research-20261202/el2_audit_libs'),str(SRC)]
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
    r=Casts(edition);c=r.c
    for mass in ['CLSN','DECN']:
      for order in [['WEAK','ENWO'],['ENWO','WEAK']]:
        r.board('plain');target=c.summon(0,'GBAT')
        for card in order+['ZAPP',mass]:
          c.add_card(0,card);ok=r.cast(0,card,[target] if card in ['WEAK','ZAPP'] else [])
          out.append(dict(edition=edition,mass=mass,order=order,step=card,accepted=ok,snapshot=r.snapshot()))
(OUTPUT/'native_cleanse_order.json').write_text(json.dumps(out,indent=2)+'\n')
print([(x['edition'],x['mass'],x['order'],[(c['card'],c['damage']) for c in x['snapshot']['army'][0]]) for x in out if x['step']==x['mass']])
