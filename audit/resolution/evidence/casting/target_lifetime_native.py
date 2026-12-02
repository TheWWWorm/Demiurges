import json, pathlib, sys
root = pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
sys.path.insert(0,str(root))
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
    for modifier in ['STRG','SHSK']:
        for spell in ['CNBL','CANV','CLON','PLMR']:
            r=Casts(edition); r.board('plain'); c=r.c
            for code,args in [(modifier,[2]),('REDR',[2]),('MNTH',[])]:
                c.add_card(0,code); assert r.cast(0,code,args)
            creature=next(x for x in r.snapshot()['army'][0] if x['id']==2)
            c.creature(2,damage=creature['toughness']-1)
            c.hero(0,mana=50,health=20);c.hero(1,mana=50,health=20);c.set_phase(2,0)
            c.add_card(0,spell); before=r.snapshot(); accepted=r.cast(0,spell,[2]); after=r.snapshot()
            out.append(dict(edition=edition,modifier=modifier,spell=spell,accepted=accepted,before=before,after=after))
            print(edition,modifier,spell,accepted,after['health'],after['army'][0],flush=True)
pathlib.Path(__file__).with_name('target-lifetime-original.json').write_text(json.dumps(out,indent=2))
