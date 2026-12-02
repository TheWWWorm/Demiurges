import json,sys
from pathlib import Path
sys.dont_write_bytecode=True
import os
ROOT=Path(__file__).resolve().parents[3]
SRC=Path(os.environ.get('ETHERLORDS_INSPECTION',r'\\wsl.localhost\Ubuntu\mnt\wsl\PHYSICALDRIVE0p2\home\llm2x\Documents\etherlords\inspection'))
OUTPUT=ROOT/'build/audit-full/blue'
OUTPUT.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(ROOT/'build/audit-research-20261202/el2_audit_libs'),str(SRC)]
from verify_native_spec_casts import SpecCasts
r=SpecCasts('el1');c=r.c;out=[]
for spec,route,cards in [('ETEN','RIFT',['TGSK']),('ETEN','RIFT',['TGSK','SHSK']),('ETEN','UNSM',['TGSK']),('ETEN','PRFY',['TGSK']),('MSEN','PRFY',['TGSK']),('ETEN','expiry',['BLSS']),('GBLP','expiry',['BLSS'])]:
 r.spec_code=spec;r.board('plain')
 for code in cards:
  c.add_card(0,code);assert r.cast(0,code,[2])
 c.w.put(c.state+c.spec['lcg'],212);before=r.snapshot()
 if route=='expiry':ok=r.end_turn() and r.end_turn()
 else:
  c.add_card(0,route)
  targets=[c.w.get(next(obj for h,cc,obj in r.enchantments() if h==2)+4)] if route=='PRFY' else [2]
  ok=r.cast(0,route,targets)
 hand=[[c.w.code(s+4) for s in r.lst(h,c.spec['hand'])] for h in c.heroes]
 out.append(dict(spec=spec,route=route,cards=cards,accepted=ok,before=before,after=r.snapshot(),hand=hand,rng=c.w.get(c.state+c.spec['lcg'])))
(OUTPUT/'shared_removal_native.json').write_text(json.dumps(out,indent=2)+'\n')
print([(x['spec'],x['route'],x['cards'],x['hand'],x['after']['enchantments']) for x in out])
