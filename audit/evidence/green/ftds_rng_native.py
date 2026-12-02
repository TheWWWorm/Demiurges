import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
from verify_native_spec_casts import SpecCasts
class Probe(Abilities,SpecCasts):pass
for ed in ['el1','el2']:
 r=Probe(ed);r.spec_code='GFNR';r.board('plain');a=r.c.summon(0,'SPFG');b=r.c.summon(0,'SPFG');r.c.creature(a,damage=1)
 r.c.add_card(1,'FTDS');r.c.set_phase(2,1);assert r.cast(1,'FTDS',[]);r.c.set_phase(2,0);r.c.w.put(r.c.state+r.c.spec['lcg'],8)
 r.c.add_card(0,'ZAPP');assert r.cast(0,'ZAPP',[a]);mid=r.snapshot();midrng=r.c.w.get(r.c.state+r.c.spec['lcg']);abil=r.abilities(r.c.objects()[b])[0];ok=r.use(0,b,abil['id'],[1]);print(json.dumps({'ed':ed,'case':'FTDS_GFNR_RNG','mid':mid,'mid_rng':midrng,'accepted':ok,'after':r.snapshot(),'rng':r.c.w.get(r.c.state+r.c.spec['lcg'])}),flush=True)
