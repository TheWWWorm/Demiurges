"""Original command checks for DUEL-015 through DUEL-019.

EL2 execution is inspection 1.01; final 1.03 is separately source-verified in
shared-findings.md. No original assets or executable instructions are included.
Only --output is written. Requires the supplied inspection harnesses and pefile/
unicorn. Run with python -B.
"""
from pathlib import Path
import argparse,json,sys,struct
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--inspection',required=True,type=Path)
parser.add_argument('--dependencies',type=Path)
parser.add_argument('--output',type=Path)
args=parser.parse_args()
sys.dont_write_bytecode=True
root=args.inspection.resolve()
sys.path.insert(0,str(root))
if args.dependencies: sys.path.insert(0,str(args.dependencies.resolve()))
import pefile
from native_combat_world import code_int
from verify_native_hero_abilities import Heroes
from verify_native_spec_casts import SpecCasts,FIELDS

rows=[]
def record(**row):
    rows.append(row)
    print(json.dumps(row),flush=True)

for edition in ('el1','el2'):
    probe=SpecCasts(edition)
    for phase in ('plain','defence'):
        probe.spec_code='NONE'
        side=probe.board(phase)
        c,w,f=probe.c,probe.c.w,FIELDS[edition]
        c.spellbook(side,'STRT',charges=5)
        w.put(c.heroes[side]+f['spec'],code_int('CEXC'))
        w.put(c.heroes[side]+f['level'],20)
        w.put(c.heroes[side]+f['luck'],3)
        w.put(c.state+c.spec['lcg'],212)
        c.add_card(side,'FOGG')
        ok=probe.cast(side,'FOGG',[])
        hand=[w.code(card+4) for card in probe.lst(c.heroes[side],c.spec['hand'])]
        record(finding='DUEL-015',edition=edition,phase=phase,accepted=ok,hand=hand,rng=w.get(c.state+c.spec['lcg']))

r=Heroes('el2')
r.board('plain')
c,w=r.c,r.c.w
def cast(side,card,targets=()):
    c.set_phase(2,side)
    c.add_card(side,card)
    assert r.cast(side,card,list(targets)),(card,targets)
cast(1,'SPWB')
cast(1,'PRWR',[1])
cast(0,'OEXC')
pale=c.summon(0,'SMFX')
rat=c.summon(1,'STRT')
c.hero(1,health=20,mana=50)
w.put(c.heroes[1]+8,20)
w.put(c.heroes[1]+0x74,2)
c.set_phase(2,0)
assert r.use(0,0,[pale,3])
cast(0,'ZAPP',[rat])
before=r.snapshot()['health']
ok=c.execute(c.command('NextPhase',0))
record(finding='DUEL-017',case='regeneration after automatic Plane return',reference='EL2 1.01',accepted=bool(ok),before=before,after=r.snapshot()['health'])

pe=pefile.PE(str(root/'extracted/etherlords2/app/Etherlords2.exe'))
image=pe.get_memory_mapped_image(); base=pe.OPTIONAL_HEADER.ImageBase
def occurrences(data,needle):
    at=0
    while True:
        at=data.find(needle,at)
        if at<0: return
        yield at
        at+=1
def vtable(name):
    td=image.index(name.encode()+b'\0')-8+base
    for at in occurrences(image,struct.pack('<I',td)):
        col=at-12+base
        for ref in occurrences(image,struct.pack('<I',col)):
            vt=base+ref+4
            if c.vtable_name(vt)==name:
                return vt
    raise ValueError(name)
tables={kind:vtable('.?AVCommandCheatCastSpell'+('WithEffects' if kind=='presented' else '')+'@Combat@@') for kind in ('plain','presented')}
record(case='mapped script command RTTI',tables={k:hex(v) for k,v in tables.items()})

def command(probe,kind,card,targets,scriptflag=False):
    c,w=probe.c,probe.c.w
    obj=w.malloc(0x40)
    w.call(c.spec['command_base'],this=obj)
    w.put(obj,tables[kind]); w.put(obj+0x10,0); w.put(obj+0x14,0); w.put(obj+0x18,code_int(card))
    if scriptflag: w.uc.mem_write(obj+8,b'\x01')
    vec=w.malloc(max(4,4*len(targets)))
    for i,t in enumerate(targets): w.put(vec+4*i,t)
    for i,value in enumerate((vec,vec+4*len(targets),vec+4*len(targets))):w.put(obj+0x1c+4*i,value)
    return bool(c.execute(obj))

for ward in ('none','LSWR','STSI'):
    r.board('plain'); c,w=r.c,r.c.w
    if ward!='none': cast(0,ward,[])
    c.hero(0,mana=5)
    ok=command(r,'presented','ZAPP',[1])
    record(finding='DUEL-016',case='presented funding',reference='EL2 1.01',ward=ward,accepted=ok,mana=w.sget(c.heroes[0]+c.spec['mana']),health=r.snapshot()['health'])

s=SpecCasts('el2')
for flagged in (False,True):
    s.spec_code='CEXC';s.board('plain')
    c,w=s.c,s.c.w
    c.spellbook(0,'STRT',charges=1)
    w.put(c.heroes[0]+FIELDS['el2']['luck'],3)
    w.put(c.state+c.spec['lcg'],212)
    ok=command(s,'plain','ZAPP',[1],scriptflag=flagged)
    hand=[w.code(card+4) for card in s.lst(c.heroes[0],c.spec['hand'])]
    record(finding='DUEL-018',case='plain script specialization',reference='EL2 1.01',flagged=flagged,accepted=ok,hand=hand,rng=w.get(c.state+c.spec['lcg']))
for creature in ('BRMC','BRMZ'):
    s.spec_code='NONE';s.board('plain')
    c,w=s.c,s.c.w
    target=c.summon(1,creature)
    ok=command(s,'plain','PALN',[target],scriptflag=True)
    count=sum(1 for holder,code,_ in s.enchantments() if holder==target and code=='PALN')
    record(finding='DUEL-019',case='plain script target',reference='EL2 1.01',creature=creature,accepted=ok,enchantments=count)
if args.output:
    args.output.write_text(json.dumps({'scope':__doc__,'observations':rows},indent=2)+'\n',encoding='utf-8')
