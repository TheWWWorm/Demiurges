import json,sys
from pathlib import Path
sys.dont_write_bytecode=True
import os
ROOT=Path(__file__).resolve().parents[3]
SRC=Path(os.environ.get('ETHERLORDS_INSPECTION',r'\\wsl.localhost\Ubuntu\mnt\wsl\PHYSICALDRIVE0p2\home\llm2x\Documents\etherlords\inspection'))
OUTPUT=ROOT/'build/audit-full/blue'
OUTPUT.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(ROOT/'build/audit-research-20261202/el2_audit_libs'),str(SRC)]
from verify_native_hero_abilities import Heroes
from verify_native_creature_abilities import Abilities
r=Heroes('el2');r.prepare('OEXC','plain');c=r.c
c.add_card(0,'OEXC');assert r.cast(0,'OEXC',[])
shaman=c.summon(0,'SHSP');spirit=c.summon(0,'WRSP');pale=c.summon(0,'SMFX')
c.creature(shaman,sick=0);c.creature(spirit,sick=0,tapped=1)
out=[]
def snap(step,ok):
    obj=c.objects()[spirit]
    out.append(dict(step=step,accepted=ok,plane=c.w.get(c.w.get(obj+4)+0x2c),tapped=int(c.w.uc.mem_read(obj+c.spec['tapped'],1)[0]),combat_assignment=c.w.get(obj+0x24),snapshot=r.snapshot()))
snap('prepared',True)
snap('transfer in',r.use(0,0,[pale,spirit]))
snap('rouse',Abilities.use(r,0,shaman,0,[]))
snap('transfer out',r.use(0,1,[spirit,pale]))
snap('attack',bool(c.execute(c.command('Attack',0,spirit))))
(OUTPUT/'native_rouse_plane.json').write_text(json.dumps(out,indent=2)+'\n')
print([(x['step'],x['accepted'],x['plane'],x['tapped']) for x in out])
