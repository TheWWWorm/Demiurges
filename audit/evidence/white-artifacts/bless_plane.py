import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_artifact_uses import Artifacts
from verify_native_creature_abilities import Abilities
p=Artifacts('el2');name=next(k for k,v in p.rows.items() if v['SpellType']=='WNBL');p.prepare(name,'plain')
c=p.c;i=c.summon(0,'OUS1');c.creature(i,sick=0,tapped=0)
assert Abilities.use(p,0,i,101,[2]);assert p.use(0,0,[i])
before=p.snapshot();ok=Abilities.use(p,0,i,100,[])
print(json.dumps({'accepted':ok,'id':i,'before':before,'after':p.snapshot()}),flush=True)
