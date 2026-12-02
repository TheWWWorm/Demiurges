import json,sys
from pathlib import Path
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
from verify_native_spec_combat import SpecCombat

out=[]
for edition in ['el1','el2']:
 for cards in [('GBAT','TIWR'),('TIWR','GBAT')]:
  r=Casts(edition);r.board('plain');c=r.c
  for card in cards:
   target=c.summon(0,card);c.add_card(0,'BRRD');assert r.cast(0,'BRRD',[target]);c.hero(0,mana=30)
  c.add_card(0,'JRRG');kinds=r.kinds(r.hand_spell(0,'JRRG'));before=r.snapshot();ok=r.cast(0,'JRRG',[])
  hand=[c.w.code(row+4) for row in r.lst(c.heroes[0],c.spec['hand'])]
  out.append(dict(case='JRRG',edition=edition,cards=cards,kinds=kinds,before=before,accepted=ok,after=r.snapshot(),hand_codes=hand))
 for card in ['FMFI','MLFI']:
  r=SpecCombat(edition);r.spec_code='BFGL';r.board('plain');c=r.c;i=c.summon(0,card);c.creature(i,sick=0);c.hero(0,health=20);c.hero(1,health=1);c.set_phase(2,0)
  before=r.snapshot();assert c.execute(c.command('Attack',0,i));assert c.execute(c.command('NextPhase',0));ok=c.execute(c.command('NextPhase',1))
  out.append(dict(case='BFGL',edition=edition,card=card,before=before,accepted=ok,after=r.snapshot()))
for card in ['SMVL','BGVL']:
 r=Casts('el2');r.board('plain');c=r.c;i=c.summon(0,card);c.creature(i,sick=0);blocker=c.summon(1,'STAB');c.creature(blocker,sick=0);c.add_card(0,'LFGR');assert r.cast(0,'LFGR',[i]);before=r.snapshot()
 assert c.execute(c.command('Attack',0,i));assert c.execute(c.command('NextPhase',0));assert c.execute(c.command('Block',1,blocker,i));ok=c.execute(c.command('NextPhase',1))
 out.append(dict(case='LFGR Velos',edition='el2',card=card,before=before,accepted=ok,after=r.snapshot()))
Path(__file__).with_name('focused-native.json').write_text(json.dumps(out,indent=2))
for x in out:print(json.dumps(x),flush=True)
