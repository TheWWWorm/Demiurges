import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
for ed in ['el1','el2']:
 r=Abilities(ed)
 if ed=='el1':
  r.board('plain');r.c.add_card(0,'MNTH');assert r.cast(0,'MNTH',[0]);r.c.hero(0,health=5,mana=30)
  r.c.add_card(0,'HEAL');before=r.snapshot();ok=r.cast(0,'HEAL',[10]);print(json.dumps({'ed':ed,'case':'HEAL_MNTH','accepted':ok,'before':before,'after':r.snapshot()}),flush=True)
 for side in [0,1]:
  r.board('plain');m=r.c.summon(side,'MOBE');b=r.c.summon(side,'BEWR')
  r.c.add_card(0,'TWST');ok=r.cast(0,'TWST',[m]);mid=r.snapshot();new=r.c.summon(side,'BEWR')
  berserk={str(i):r.c.w.sget(r.c.w.get(r.c.objects()[i]+r.c.spec['stats'])+17*4) for i in [b,new]}
  print(json.dumps({'ed':ed,'case':'MOBE_NEW_BEE','side':side,'mother':m,'oldbee':b,'newbee':new,'accepted':ok,'berserk':berserk,'middle':mid,'after':r.snapshot()}),flush=True)
 r.board('plain');m=r.c.summon(1,'MOBE');b0=r.c.summon(0,'BEWR');b1=r.c.summon(1,'BEWR')
 r.c.add_card(0,'CHCM');assert r.cast(0,'CHCM',[m]);r.c.add_card(0,'TWST');assert r.cast(0,'TWST',[m])
 berserk={str(i):r.c.w.sget(r.c.w.get(r.c.objects()[i]+r.c.spec['stats'])+17*4) for i in [b0,b1]}
 print(json.dumps({'ed':ed,'case':'MOBE_STOLEN','bees':[b0,b1],'berserk':berserk,'after':r.snapshot()}),flush=True)
