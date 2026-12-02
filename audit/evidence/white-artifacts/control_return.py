import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts
for code in ['CTMN','SWMN','RZMN','TIWR']:
 p=Casts('el2');p.board('plain');c,w=p.c,p.c.w
 i=c.summon(1,code);c.creature(i,sick=0,tapped=0)
 c.add_card(0,'CHCM');assert p.cast(0,'CHCM',[i])
 c.creature(i,sick=0,tapped=0)
 e=next(e for h,s,e in p.enchantments() if h==i and s=='CHCM')
 c.set_phase(2,1);c.add_card(1,'PRFY');ok=p.cast(1,'PRFY',[w.sget(e+4)])
 obj=c.objects()[i]
 attack=bool(c.execute(c.command('Attack',1,i)))
 print(json.dumps({'card':code,'accepted':ok,'attack_accepted':attack,'id':i,'stat50':w.get(w.get(obj+0x38)+0x50),'after':p.snapshot()}),flush=True)
