"""Independent original specialization branch probes. Only the roll result is forced.
Original caller/trial records locate the semantic branch; no effect routine is replaced.
EL2 image is inspection 1.01, with final-version differences explicitly reviewed elsewhere.
"""
import json, sys
from pathlib import Path
sys.dont_write_bytecode = True
ROOT = '/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection'
OUT = Path('/mnt/c/projects/Demiurges/build/audit-full/native-model')
sys.path[:0] = [ROOT, ROOT + '/oracle-env/lib/python3.12/site-packages']
from verify_native_spec_casts import SpecCasts, FIELDS
from verify_native_hero_abilities import Heroes
from verify_native_creature_abilities import Abilities
from native_combat_world import code_int, parse_reg
from unicorn import UC_HOOK_CODE
from unicorn.x86_const import UC_X86_REG_EAX, UC_X86_REG_ECX, UC_X86_REG_EIP, UC_X86_REG_ESP

CASES = []
def case(spec, action, units=(), setup=(), side=0, **extra):
    row = dict(spec=spec, side=side, action=action, units=list(units), setup=list(setup))
    row.update(extra); CASES.append(row)

case('GMTM', ['cast',0,'ZAPP',[1]], setup=[[1,'MNTH',[]]])
case('MNCH', ['cast',0,'ZAPP',[1]])
case('RLSS', ['cast',0,'LGST',[]], units=[[0,'STRT'],[1,'STRT']])
case('BMWM', ['cast',0,'MDWP',[1]], hands=[[],['GROG','GROG']])
case('RMBD', ['cast',0,'BRRL',[1]], side=1, mana=[20,5])
case('RMBD', ['end',1], setup=[[0,'MNBN',[]]], mana=[5,20])
case('UHGW', ['cast',0,'HUNG',[2]], units=[[1,'GROG']], setup=[[1,'SLRP',[2]]])
case('BPRC', ['cast',0,'PRFY',[{'enchant':[2,'STRG',0]}]], units=[[1,'STRT']], setup=[[1,'STRG',[2]],[1,'STRG',[2]]])
case('RPLO', ['cast',0,'CNBL',[2]], units=[[0,'KBWR']])
case('GFNS', ['cast',0,'FRNT',[]], units=[[0,'KBWR'],[1,'STRT']])
case('UGUS', ['cast',0,'GRUN',[]], units=[[0,'KBWR'],[1,'STRT']])
case('UMBD', ['cast',0,'MDBL',[]], side=1, hands=[[],['GROG']*7])
case('BVLD', ['cast',0,'SMVL',[]])
case('GHLD', ['cast',0,'SWHL',[]])
case('CEXC', ['cast',0,'ZAPP',[1]], books=[[['GROG',7]],[]])
case('RSFN', ['cast',0,'ZAPP',[1]], books=[[['ZAPP',3]],[]], charged=True)
case('STHN', ['cast',0,'ZAPP',[1]], books=[[['ZAPP',7]],[]], charged=True)
case('MSEN', ['cast',0,'PRFY',[{'enchant':[2,'STRG',0]}]], units=[[1,'STRT']], setup=[[1,'STRG',[2]]], side=1, editions=['el1'])
case('ETEN', ['cast',0,'PRFY',[{'enchant':[2,'STRG',0]}]], units=[[1,'STRT']], setup=[[1,'STRG',[2]]], side=1, editions=['el1'])
case('RBNO', ['hero',0,'BROT',[2,3]], units=[[0,'KBWR'],[1,'STRT']], setup=[[0,'BROT',[]]])
case('GSLO', ['hero',0,'SPLK',[2]], units=[[0,'KBWR']], setup=[[0,'SPLK',[]]])
case('BENG', ['hero',0,'ENRG',[2]], units=[[0,'KBWR'],[0,'STRT']], setup=[[0,'ENRG',[]]], resting=[2,3], repeat=True, repeat_targets=[3])
case('BRST', ['hero',0,'RPST',[0]], units=[[0,'STRT'],[0,'STRT']], setup=[[0,'ZAPP',[2]],[0,'ZAPP',[3]],[0,'RPST',[]]], repeat=True, repeat_targets=[0])
case('BMZP', ['end',1], units=[[0,'BRMZ']])
case('BSGP', ['end',1], units=[[0,'KBWR'],[1,'STRT']], setup=[[0,'SFGS',[]]])
case('GBLP', ['end',2], units=[[0,'KBWR']], setup=[[0,'BLSS',[2]]])
case('ETTI', ['end',1], units=[[1,'STRT']], setup=[[0,'ZAPP',[2]]], side=1)
case('UFLP', ['end',1], units=[[1,'STRT']], setup=[[0,'FLOD',[]]], side=1, resting=[2])
case('RSMP', ['end',1], units=[[1,'STRT']], setup=[[0,'SMOK',[]]], side=1, resting=[2])
case('QIHN', ['end',1], side=1, books=[[],[['GROG',7],['KBWR',7]]])
case('GSWS', ['cast',0,'ZAPP',[2]], units=[[1,'STRT']], setup=[[0,'SPWB',[]]])
case('UWLS', ['cast',0,'CLIG',[2]], units=[[0,'KBWR']], setup=[[0,'WTLK',[2]]])
for spec, card in [('RKBC','KBEL'),('UAVC','AVEL'),('BCTR','RZMN'),('UOCR','GBBR'),('UMTD','LMMN'),('RORT','ORWR'),('GSNV','LASN'),('BFGL','MLFI'),('GTRL','TNSA'),('RBTD','GBAT')]:
    case(spec, ['combat',2,-1], units=[[0,card]], hands=[[],['GROG','GROG']])
case('BPTD', ['combat',2,-1], units=[[0,'PTRS']], setup=[[1,'STWO',[]]])
case('BPTD', ['combat',2,3], units=[[0,'PTRS'],[1,'TIWK']], setup=[[1,'STRG',[3]]])
case('GBHD', ['combat',2,3], units=[[0,'BEHD'],[1,'GBAT']])
case('BWIT', ['combat',2,3], units=[[0,'TIWR'],[1,'WLIL']], side=1)
case('GHRI', ['combat',2,3], units=[[0,'MYHO'],[1,'MYHO']], side=1)
case('RWSW', ['combat',2,3], units=[[0,'GROG'],[1,'WLBR']], side=1)
case('UWAW', ['combat',2,3], units=[[0,'GBAT'],[1,'WLAR']], side=1)
for spec, card in [('RRTR','STRT'),('GFNR','SPFG')]:
    case(spec, ['cast',0,'CLIG',[2]], units=[[1,card]], side=1, mana=[30,0])
for spec in ['IRSK','DRSK','DRSL','FRBD']:
    case(spec, ['combat',2,-1], units=[[0,'GROG']], side=1)
for spec in ['ATMF','WRBD']:
    case(spec, ['cast',0,'ZAPP',[1]], units=[[0,'STRT']], side=1)
case('RVVE', ['combat',2,-1], units=[[0,'GROG']], side=1, health=[20,2])
case('GFNR', ['creature',0,2,[3]], units=[[0,'SPFG'],[1,'STRT']])
case('RMBD', ['cast',0,'BRRL',[1]], side=0, mana=[20,5])
case('BMWM', ['cast',0,'MDWP',[1]], units=[[1,'STRT']], setup=[[1,'REDR',[2]]], hands=[[],['ZAPP','ZAPP']])

def cast(r, side, code, targets):
    r.c.set_phase(2,side)
    r.c.add_card(side,code)
    return r.cast(side,code,targets)

def normalize(r):
    snap = r.snapshot()
    snap['enchantments'] = [[h, code if all('A'<=c<='Z' or '0'<=c<='9' for c in code) else '<internal>'] for h,code in snap['enchantments']]
    snap['hand_codes'] = [[r.c.w.code(s+4) for s in r.lst(h,r.c.spec['hand'])] for h in r.c.heroes]
    snap['book'] = []
    for h in r.c.heroes:
        off,size,at = (0x44,0x18,0x14) if r.edition=='el2' else (0x3c,8,4)
        b,e=r.c.w.get(h+off),r.c.w.get(h+off+4)
        snap['book'].append([r.c.w.sget(p+at) for p in range(b,e,size)] if b else [])
    return snap

rows=[]
only = next((set(map(int, a[7:].split(','))) for a in sys.argv[1:] if a.startswith('--only=')), None)
suffix = next((a[9:] for a in sys.argv[1:] if a.startswith('--suffix=')), '')
for edition in ['el1','el2']:
    r=SpecCasts(edition); c,w,f=r.c,r.c.w,FIELDS[edition]
    trace=[]; forced=0
    def roll(uc,address,size,data):
        sp=uc.reg_read(UC_X86_REG_ESP); hero=uc.reg_read(UC_X86_REG_ECX)
        trials=w.sget(sp+4); code=w.code(hero+f['spec']); caller=w.get(sp)
        hits=trials*forced
        stack=[f'{w.get(sp+i):08x}' for i in range(8,52,4) if 0x400000 <= w.get(sp+i) < 0x800000]
        trace.append(dict(code=code,trials=trials,successes=hits,caller=f'{caller:08x}',stack_code_words=stack))
        uc.reg_write(UC_X86_REG_EAX,hits); uc.reg_write(UC_X86_REG_EIP,caller); uc.reg_write(UC_X86_REG_ESP,sp+8)
    w.uc.hook_add(UC_HOOK_CODE,roll,begin=0x66a8e0 if edition=='el1' else 0x63470e,end=0x66a8e0 if edition=='el1' else 0x63470e)
    for case_index, cfg in enumerate(CASES):
      if only is not None and case_index not in only: continue
      if edition not in cfg.get('editions',['el1','el2']): continue
      for forced in [0,1]:
        row=dict(edition=edition,version='original EL1' if edition=='el1' else 'inspection EL2 1.01',case_index=case_index,spec=cfg['spec'],forced=forced,config=cfg)
        try:
          c.new_battle(lcg=212)
          for side,h in enumerate(c.heroes):
            c.hero(side,health=20,mana=200,channels=3,level=1); w.put(h+8,20)
            w.put(h+(0x68 if edition=='el1' else 0x74),0xffffffff)
            w.put(h+f['spec'],0)
          c.set_phase(2,0)
          for side,card in cfg['units']: c.creature(c.summon(side,card),sick=False)
          for side,card,targets in cfg['setup']: assert cast(r,side,card,targets), ('setup',card)
          for uid in cfg.get('resting',[]): c.creature(uid,tapped=True)
          for side,h in enumerate(c.heroes):
            c.hero(side,health=cfg.get('health',[20,20])[side],mana=cfg.get('mana',[30,30])[side])
            for card in cfg.get('hands',[[],[]])[side]: c.add_card(side,card)
            for k,(card,charges) in enumerate(cfg.get('books',[[],[]])[side]): c.spellbook(side,card,k,charges)
            w.put(h+f['spec'],code_int(cfg['spec']) if side==cfg['side'] else 0)
            w.put(h+f['level'],20)
          w.uc.mem_write(c.state+f['enable'],b'\1'); c.set_phase(2,0)
          action=cfg['action']; trace.clear()
          if action[0]=='cast':
            _,side,card,targets=action
            targets=list(targets)
            for i,t in enumerate(targets):
              if isinstance(t,dict):
                holder,code,index=t['enchant']; ptr=[e for h,cc,e in r.enchantments() if h==holder and cc==code][index]; targets[i]=w.sget(ptr+4)
            c.add_card(side,card)
            if cfg.get('charged'): c.charge(side,card,0)
            row['before']=normalize(r); row['accepted']=r.cast(side,card,targets)
          elif action[0]=='hero':
            _,side,card,targets=action
            abilities=Heroes.hero_abilities(r,side); at=next(x['position'] for x in abilities if x['code']==card)
            row['before']=normalize(r); row['accepted']=Heroes.use(r,side,at,targets)
          elif action[0]=='creature':
            _,side,uid,targets=action
            ability=Abilities.abilities(r,c.objects()[uid])[0]
            row['before']=normalize(r); row['accepted']=Abilities.use(r,side,uid,ability['id'],targets)
          elif action[0]=='combat':
            _,attacker,blocker=action
            row['before']=normalize(r)
            row['accepted']=bool(c.execute(c.command('Attack',0,attacker)))
            assert c.execute(c.command('NextPhase',0))
            if blocker>=0: row['blocked']=bool(c.execute(c.command('Block',1,blocker,attacker)))
            assert c.execute(c.command('NextPhase',1))
          else:
            row['before']=normalize(r); row['accepted']=all(r.end_turn() for _ in range(action[1]))
          row['after']=normalize(r)
          if cfg.get('repeat'):
            row['repeated']=Heroes.use(r,side,at,cfg.get('repeat_targets',targets))
            row['after_repeated']=normalize(r)
          row['trace']=trace.copy()
        except Exception as e: row['error']=repr(e)
        rows.append(row)
        print(edition,cfg['spec'],forced,'ERROR '+row['error'] if 'error' in row else 'calls '+str(len(row['trace'])),flush=True)
    (OUT/('spec-original'+suffix+'.json')).write_text(json.dumps(rows,indent=2)+'\n')
(OUT/'spec-cases.json').write_text(json.dumps(CASES,indent=2)+'\n')
print('total',len(rows),'errors',sum('error' in x for x in rows))
