import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_artifact_uses import Artifacts
from verify_native_spec_casts import SpecCasts
class Probe(Artifacts,SpecCasts):pass
def hand(p):return [p.c.w.code(row+4) for row in p.lst(p.c.heroes[0],p.c.spec['hand'])]
for spell in ['ETAM','WNBL','PCDU']:
 p=Probe('el1');p.spec_code='ETEN';name=next(k for k,v in p.rows.items() if v['SpellType']==spell);p.prepare(name,'plain')
 used=p.use(0,0,[3] if spell in ['ETAM','WNBL'] else [])
 p.c.add_card(0,'CLSN');ok=p.cast(0,'CLSN',[])
 print(json.dumps({'spell':spell,'used':used,'cleanse':ok,'hand':hand(p),'after':p.snapshot()}),flush=True)
for spell in ['WNMG','WNHR','RDKN']:
 p=Probe('el1');p.spec_code='NONE';name=next(k for k,v in p.rows.items() if v['SpellType']==spell);p.prepare(name,'plain');p.use(0,0,[])
 p.c.add_card(0,'GRUN');ok=p.cast(0,'GRUN',[])
 held=hand(p);recast=p.cast(0,spell,[]) if spell in held else None
 print(json.dumps({'spell':spell,'revived':ok,'hand_before_recast':held,'recast':recast,'after':p.snapshot()}),flush=True)
