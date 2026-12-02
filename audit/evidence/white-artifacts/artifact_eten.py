import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_artifact_uses import Artifacts
from verify_native_spec_casts import SpecCasts
class Probe(Artifacts,SpecCasts):pass
for spell in ['ETAM','DMRD','WRBN','LNRD','RDIS','WNPZ','RDCM','RDDF','WNBL','PCDU']:
 p=Probe('el1');p.spec_code='ETEN'
 name=next(k for k,v in p.rows.items() if v['SpellType']==spell)
 p.prepare(name,'plain')
 if spell=='RDDF':p.c.set_phase(3,0)
 used=p.use(0,0,[3] if spell in ['ETAM','RDIS','WNPZ','RDCM','WNBL'] else [])
 es=[x for x in p.enchantments() if x[1]==spell]
 if not es: print(json.dumps({'spell':spell,'used':used,'error':'no enchantment'}));continue
 holder,code,e=es[0]
 p.c.set_phase(2,0);p.c.add_card(0,'PRFY');offered=p.candidates(p.hand_spell(0,'PRFY'));target=p.c.w.sget(e+4)
 ok=p.cast(0,'PRFY',[target])
 hand=[p.c.w.code(row+4) for row in p.lst(p.c.heroes[0],p.c.spec['hand'])]
 recast=None
 if spell in hand:
  if spell=='RDDF':p.c.set_phase(3,0)
  recast=p.cast(0,spell,[3] if spell in ['ETAM','RDIS','WNPZ','RDCM','WNBL'] else [])
 print(json.dumps({'spell':spell,'used':used,'legal_targets':offered,'selected_id':target,'dispel':ok,'returned_hand':hand,'recast':recast,'after':p.snapshot()}),flush=True)
