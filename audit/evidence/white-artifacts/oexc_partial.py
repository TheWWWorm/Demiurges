import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_hero_abilities import Heroes
for obstruction in ['none','locked','ward_one_ether','sealed']:
 p=Heroes('el2');p.prepare('OEXC','pale')
 c,w=p.c,p.c.w
 if obstruction=='locked':
  c.add_card(0,'PRBN');assert p.cast(0,'PRBN',[2])
 if obstruction=='ward_one_ether':
  c.add_card(0,'PRWR');assert p.cast(0,'PRWR',[0])
 if obstruction=='sealed':
  c.add_card(0,'PLSL');assert p.cast(0,'PLSL',[])
 c.hero(0,mana=2 if obstruction=='ward_one_ether' else 30)
 a=next(x for x in p.hero_abilities(0) if x['code']=='OEXC')
 def snap():
  s=p.snapshot();s['plane']={i:bool(w.get(w.get(c.objects()[i]+4)+0x2c)) for i in [2,5]};s['used']=int(w.uc.mem_read(a['object']+0x18,1)[0]);return s
 before=snap();offered=p.vectors(a['object'],0);accepted=p.use(0,a['position'],[5,2])
 print(json.dumps({'obstruction':obstruction,'offered':[5,2] in offered,'before':before,'accepted':accepted,'after':snap()}),flush=True)
