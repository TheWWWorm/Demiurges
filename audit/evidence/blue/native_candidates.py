import json,sys
from pathlib import Path
sys.dont_write_bytecode=True
import os
ROOT=Path(__file__).resolve().parents[3]
SRC=Path(os.environ.get('ETHERLORDS_INSPECTION',r'\\wsl.localhost\Ubuntu\mnt\wsl\PHYSICALDRIVE0p2\home\llm2x\Documents\etherlords\inspection'))
OUTPUT=ROOT/'build/audit-full/blue'
OUTPUT.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(ROOT/'build/audit-research-20261202/el2_audit_libs'),str(SRC)]
from verify_native_spell_casts import Casts
from verify_native_spec_casts import SpecCasts
out=[]
for edition in ['el1','el2']:
    r=Casts(edition); r.board('plain');c=r.c
    c.summon(0,'LMWD');c.summon(0,'LMWD');target=c.summon(1,'LMMN');c.add_card(0,'LSUS')
    spell=r.hand_spell(0,'LSUS');vt=c.w.get(spell);fn=c.w.get(vt+4)
    row={'edition':edition,'case':'LSUS discounted LMMN','cast_fn':hex(fn),'before':r.snapshot(),'accepted':r.cast(0,'LSUS',[target]),'after':r.snapshot()};out.append(row)
    for seed in [1,2,212]:
        r.board('plain');c=r.c
        for code in ['TIWR','KBWR','AVAS','GBAT','GROG']:c.add_card(1,code)
        c.add_card(0,'CURS');c.w.put(c.state+c.spec['lcg'],seed)
        spell=r.hand_spell(0,'CURS');vt=c.w.get(spell);fn=c.w.get(vt+4)
        ok=r.cast(0,'CURS',[1]);hand=[c.w.code(s+4) for s in r.lst(c.heroes[1],c.spec['hand'])]
        out.append({'edition':edition,'case':'CURS random selection','cast_fn':hex(fn),'seed':seed,'accepted':ok,'hand':hand,'rng':c.w.get(c.state+c.spec['lcg'])})
    r=SpecCasts(edition);r.spec_code='UHGW';r.board('plain');c=r.c
    target=c.summon(1,'STRT')
    for code,targets in [('SHSK',[target]),('SLRP',[target]),('HUNG',[target]),('RIFT',[target])]:
        c.add_card(0,code);c.w.put(c.state+c.spec['lcg'],212)
        ok=r.cast(0,code,targets)
        out.append({'edition':edition,'case':'HUNG persistent no-regeneration','spell':code,'accepted':ok,'after':r.snapshot(),'enchantment_classes':[(h, c.vtable_name(c.w.get(obj))) for h,cc,obj in r.enchantments()]})
    r=Casts(edition);r.board('plain');c=r.c
    target=c.summon(1,'STRT');other=c.summon(1,'STRT')
    for code,targets in [('SLRP',[target]),('SLRP',[other]),('STAT',[target]),('CHCM',[target])]:
        c.add_card(0,code);assert r.cast(0,code,targets)
    ench=next(obj for h,cc,obj in r.enchantments() if cc=='CHCM')
    c.add_card(0,'PRFY');assert r.cast(0,'PRFY',[c.w.get(ench+4)])
    c.hero(0,mana=30);c.hero(1,mana=1);c.add_card(0,'FRWA')
    before=r.snapshot();ok=r.cast(0,'FRWA',[])
    out.append({'edition':edition,'case':'CHCM army order','before':before,'accepted':ok,'after':r.snapshot()})
(OUTPUT/'native_candidates.json').write_text(json.dumps(out,indent=2)+'\n')
print(json.dumps(out,indent=2))
