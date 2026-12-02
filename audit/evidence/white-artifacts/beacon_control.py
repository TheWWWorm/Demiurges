import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_creature_abilities import Abilities
p=Abilities('el2');p.board('plain');c,w=p.c,p.c.w
victim=c.summon(1,'OUS1');c.creature(victim,sick=0,tapped=0)
own_companion=c.summon(0,'OUS2');foe_companion=c.summon(1,'OUS3')
c.set_phase(2,1);assert p.use(1,victim,101,[3])
c.set_phase(2,0)
for card in ['PRGD','CHCM']:
 c.add_card(0,card);assert p.cast(0,card,[victim])
c.creature(victim,sick=0,tapped=0)
assert p.use(0,victim,100,[])
c.set_phase(2,1)
def snap():
 s=p.snapshot();s['plane']={i:bool(w.get(w.get(c.objects()[i]+4)+0x2c)) for i in [victim,own_companion,foe_companion]};return s
before=snap();ok=p.use(1,victim,101,[4])
print(json.dumps({'target':victim,'caster_companion':own_companion,'original_owner_companion':foe_companion,'accepted':ok,'before':before,'after':snap()}),flush=True)
