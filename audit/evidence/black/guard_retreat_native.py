import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
 r=Casts(edition);r.board('plain');c=r.c
 c.spec['commands']['Retreat']=(0x75e6bc,0x10) if edition=='el1' else (0x734fd4,0x18)
 a=c.summon(0,'KBWR');b=c.summon(0,'KBGD')
 for i in [a,b]:c.creature(i,sick=0);assert c.execute(c.command('Attack',0,i))
 def order():return[c.w.get(p+0x10)for p in r.lst(c.state,0x28)]
 before=order();assert before==[a,b],before
 ok=c.execute(c.command('Retreat',0,a))
 row=dict(edition=edition,before=before,accepted=ok,after=order());out.append(row);print(json.dumps(row),flush=True)
 Path(__file__).with_name('guard-retreat-native.json').write_text(json.dumps(out,indent=2))
