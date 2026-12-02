import json,pathlib,sys
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
sys.path.insert(0,str(root))
from verify_native_spell_casts import Casts
out=[]
for spell in ['GIFT','OBLS','OCLV']:
    for survives in [False,True]:
        r=Casts('el2'); r.board('plain'); c=r.c
        setup=([('SHSK',[2])] if survives else [])+[('REDR',[2]),('MNTH',[])]
        for code,args in setup:
            c.add_card(0,code); assert r.cast(0,code,args)
        if not survives:
            unit=next(x for x in r.snapshot()['army'][0] if x['id']==2)
            c.creature(2,damage=unit['toughness']-1)
        c.hero(0,mana=50,health=20); c.add_card(0,spell)
        before=r.snapshot(); fault=''
        try: accepted=r.cast(0,spell,[2])
        except Exception as exc: accepted=None; fault=str(exc)
        try: after=r.snapshot()
        except Exception as exc: after={'snapshot_fault':str(exc)}
        after['hand_codes']=[[c.w.code(s+4) for s in r.lst(h,c.spec['hand'])] for h in c.heroes]
        result=dict(edition='el2',spell=spell,survives=survives,accepted=accepted,fault=fault,before=before,after=after)
        out.append(result); print(spell,survives,accepted,after.get('mana'),after.get('health'),after.get('hand_codes'),fault,flush=True)
        pathlib.Path(__file__).with_name('extra-targets-original.json').write_text(json.dumps(out,indent=2))
pathlib.Path(__file__).with_name('extra-targets-original.json').write_text(json.dumps(out,indent=2))
