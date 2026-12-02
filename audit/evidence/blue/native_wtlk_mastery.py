import json,sys
from pathlib import Path
sys.dont_write_bytecode=True
import os
ROOT=Path(__file__).resolve().parents[3]
SRC=Path(os.environ.get('ETHERLORDS_INSPECTION',r'\\wsl.localhost\Ubuntu\mnt\wsl\PHYSICALDRIVE0p2\home\llm2x\Documents\etherlords\inspection'))
OUTPUT=ROOT/'build/audit-full/blue'
OUTPUT.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(ROOT/'build/audit-research-20261202/el2_audit_libs'),str(SRC)]
from verify_native_spec_casts import SpecCasts,FIELDS
out=[]
for edition in ['el1','el2']:
    r=SpecCasts(edition);r.spec_code='UWLS';c=r.c
    for mastery in [False,True]:
      for setup in ['plain','STAT','SHSK','ENWO','TIQN','DRGS']:
        r.board('plain')
        if not mastery:c.w.put(c.heroes[0]+FIELDS[edition]['spec'],0)
        if setup=='TIQN':c.summon(0,'TIQN')
        elif setup!='plain':
          c.add_card(0,setup);assert r.cast(0,setup,[] if setup in ['ENWO','DRGS'] else [2])
        for card,targets in [('WTLK',[2]),('RIFT',[2])]:
          c.add_card(0,card);c.w.put(c.state+c.spec['lcg'],212);ok=r.cast(0,card,targets)
          out.append(dict(edition=edition,setup=setup,mastery=mastery,step=card,accepted=ok,snapshot=r.snapshot()))
(OUTPUT/'native_wtlk_mastery.json').write_text(json.dumps(out,indent=2)+'\n')
print([(x['edition'],x['setup'],x['mastery'],x['step'],x['accepted'],x['snapshot']['health']) for x in out if x['step']=='RIFT'])
