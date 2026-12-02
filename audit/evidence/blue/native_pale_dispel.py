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
r=Heroes('el2');c=r.c;out=[]
for route in ['CLNP','PRFY','FLIC','WHAS','CLSN','DECN']:
 r.prepare('OEXC','plain');pale=c.summon(0,'SMFX')
 sacrifice=c.summon(0,'STRT')
 assert r.use(0,0,[pale,2])
 for code,args in [('SHSK',[pale]),('COMT',[4,pale])]:
  c.add_card(0,code);assert r.cast(0,code,args)
 before=r.snapshot()
 ench=c.w.get(next(obj for h,cc,obj in r.enchantments() if h==pale and cc=='SHSK')+4)
 c.add_card(0,route);ok=r.cast(0,route,[sacrifice,ench] if route=='WHAS' else [ench] if route in ['CLNP','PRFY','FLIC'] else [])
 obj=c.objects()[pale]
 out.append(dict(route=route,accepted=ok,before=before,after=r.snapshot(),pale=pale,plane=c.w.get(c.w.get(obj+4)+0x2c) if obj else None))
(OUTPUT/'native_pale_dispel.json').write_text(json.dumps(out,indent=2)+'\n')
print([(x['route'],x['accepted'],x['plane'],x['after']['army'][0],x['after']['grave']) for x in out])
