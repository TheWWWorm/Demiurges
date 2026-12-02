import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
r=Abilities('el2');side,t=r.prepare('OUS1','plain')
assert r.use(0,t,101,[2]);r.c.add_card(0,'LFGR');assert r.cast(0,'LFGR',[t]);r.c.creature(t,tapped=0,sick=0);assert r.use(0,t,100,[])
before=r.snapshot();r.c.add_card(0,'FRNT');ok=r.cast(0,'FRNT',[]);print(json.dumps({'ed':'el2','case':'PLANE_GUARD_FRNT','accepted':ok,'before':before,'after':r.snapshot(),'plane':bool(r.c.w.get(r.c.w.get(r.c.objects()[t]+4)+0x2c))}),flush=True)
