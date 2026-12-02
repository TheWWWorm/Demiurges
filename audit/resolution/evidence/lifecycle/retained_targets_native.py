import json,pathlib,sys,os
sys.dont_write_bytecode=True
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'))
sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
out=[]
for edition in ['el1','el2']:
 for modifier in ['WRBN','ENWO','WLLV','WLIF']:
  for spell in ['CANV','PLMR']:
   r=Abilities(edition);c=r.c
   if modifier in ['WLLV','WLIF']:
    side,target=r.prepare(modifier,'plain')
    ability=r.abilities(c.objects()[target])[0]
    used=r.use(0,target,ability['id'],[3])
    print('ability',edition,modifier,ability,used,flush=True)
   else:
    r.board('plain');target=2
    c.add_card(0,modifier);assert r.cast(0,modifier,[])
   for code,args in [('REDR',[target]),('MNTH',[])]:
    c.add_card(0,code);assert r.cast(0,code,args)
   unit=next(x for x in r.snapshot()['army'][0] if x['id']==target)
   c.creature(target,damage=unit['toughness']-1)
   c.hero(0,mana=50,health=20);c.hero(1,mana=50,health=20)
   c.add_card(0,spell);before=r.snapshot();accepted=r.cast(0,spell,[target]);after=r.snapshot()
   out.append(dict(edition=edition,modifier=modifier,spell=spell,accepted=accepted,before={k:unit[k] for k in ['power','toughness']},health=after['health']))
   print(edition,modifier,spell,accepted,unit,after['health'],flush=True)
pathlib.Path(__file__).with_name('retained-targets-original.json').write_text(json.dumps(out,indent=2))
