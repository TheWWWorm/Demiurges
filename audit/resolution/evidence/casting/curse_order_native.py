import json,pathlib,sys
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
    r=Casts(edition);r.board('plain');c=r.c
    for code in ['TIWR','KBWR','AVAS','GBAT','GROG']:c.add_card(1,code)
    before=[c.w.code(s+4) for s in r.lst(c.heroes[1],c.spec['hand'])]
    c.add_card(0,'CURS');c.w.put(c.state+c.spec['lcg'],1);assert r.cast(0,'CURS',[1])
    after=[c.w.code(s+4) for s in r.lst(c.heroes[1],c.spec['hand'])]
    out.append(dict(edition=edition,seed=1,before=before,after=after));print(out[-1],flush=True)
pathlib.Path(__file__).with_name('curse-order-original.json').write_text(json.dumps(out,indent=2))
