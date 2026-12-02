import sys,json,pathlib,os
root=pathlib.Path(os.environ.get('ETHERLORDS_INSPECTION','/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'));sys.path.insert(0,str(root))
from verify_native_creature_abilities import Abilities
from verify_native_spec_casts import SpecCasts,FIELDS
from native_combat_world import code_int
class Probe(Abilities,SpecCasts):pass
for ed in ['el1','el2']:
 r=Probe(ed);r.spec_code='NONE';r.board('plain');m=r.c.summon(0,'MOBE');b=r.c.summon(0,'BEWR')
 r.c.add_card(0,'ENWO');assert r.cast(0,'ENWO',[])
 r.c.add_card(0,'WEAK');assert r.cast(0,'WEAK',[m])
 r.c.add_card(0,'SFGS');assert r.cast(0,'SFGS',[]);r.c.hero(0,mana=0);ok=r.end_turn();berserk=r.c.w.sget(r.c.w.get(r.c.objects()[b]+r.c.spec['stats'])+17*4)
 print(json.dumps({'ed':ed,'case':'MOBE_END_DEATH','accepted':ok,'berserk':berserk,'after':r.snapshot()}),flush=True)
 r=Probe(ed);r.spec_code='NONE';r.board('plain');t=r.c.summon(0,'TNSA');s=r.c.summon(1,'SPFG')
 for card,target in [('ETCH',0),('MNTH',0),('COPL',0),('COPL',1)]:
  r.c.add_card(0,card);assert r.cast(0,card,[target])
 f=FIELDS[ed];r.c.w.put(r.c.heroes[1]+f['spec'],code_int('WRBD'));r.c.w.put(r.c.heroes[1]+f['level'],20)
 r.c.hero(0,mana=2,health=20);r.c.hero(1,mana=30,health=20);r.c.w.put(r.c.state+r.c.spec['lcg'],8)
 r.c.set_phase(2,1);a=r.abilities(r.c.objects()[s])[0];ok=r.use(1,s,a['id'],[t])
 print(json.dumps({'ed':ed,'case':'REGEN_PAYMENT_REENTRANT','accepted':ok,'after':r.snapshot(),'rng':r.c.w.get(r.c.state+r.c.spec['lcg'])}),flush=True)
