import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_creature_abilities import Abilities
p=Abilities('el2');p.board('plain');c,w=p.c,p.c.w
def cast(side,code,target=()):
 c.set_phase(2,side);c.add_card(side,code);assert p.cast(side,code,list(target)),code
weak=c.summon(0,'OUS2');strong=c.summon(1,'OUD1')
c.creature(weak,sick=0,tapped=0);c.creature(strong,sick=0,tapped=0)
assert p.use(0,weak,101,[2])
c.set_phase(2,1);assert p.use(1,strong,101,[])
cast(1,'PLWP');cast(0,'RIOT',[strong])
for _ in range(3):cast(0,'ZAPP',[strong])
before=p.snapshot();ok=c.execute(c.command('NextPhase',0))
planes={i:bool(w.get(w.get(c.objects()[i]+4)+0x2c)) for i in [weak,strong] if c.objects()[i]}
print(json.dumps({'accepted':bool(ok),'weak':weak,'strong':strong,'before':before,'after':p.snapshot(),'planes':planes}),flush=True)
