import json,pathlib,sys
root=pathlib.Path('/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
sys.path.insert(0,str(root))
from verify_native_spell_casts import Casts
out=[]
for edition in ['el1','el2']:
    for survives in [False,True]:
        r=Casts(edition); r.board('plain'); c=r.c
        setup=([('SHSK',[2])] if survives else [])+[('REDR',[2]),('MNTH',[])]
        for code,args in setup:
            c.add_card(0,code); assert r.cast(0,code,args)
        e=next(e for h,code,e in r.enchantments() if h==2 and code=='REDR')
        selected=c.w.get(e+4)
        c.hero(0,mana=50,health=20); c.add_card(0,'FLIC')
        before=r.snapshot(); active_before=c.w.get(e+0x14)
        fault=''
        try: accepted=r.cast(0,'FLIC',[selected])
        except Exception as exc: accepted=None; fault=str(exc)
        after=r.snapshot()
        result=dict(edition=edition,survives=survives,accepted=accepted,fault=fault,active_before=active_before,active_after=c.w.get(e+0x14),before=before,after=after)
        out.append(result); print(edition,survives,accepted,after['mana'],after['health'],'active',active_before,c.w.get(e+0x14),fault,flush=True)
pathlib.Path(__file__).with_name('flic-lifetime-original.json').write_text(json.dumps(out,indent=2))
