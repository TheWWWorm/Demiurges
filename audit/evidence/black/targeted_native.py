import json,sys
from pathlib import Path
sys.path.insert(0, '/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_spell_casts import Casts

out=[]
for hp in [20,1]:
    r=Casts('el2'); r.board('plain'); c=r.c
    c.hero(0,health=10); c.hero(1,health=hp)
    c.set_phase(2,1); c.add_card(1,'ENBR'); assert r.cast(1,'ENBR',[1])
    c.set_phase(2,0); c.add_card(0,'TPLF'); accepted=r.cast(0,'TPLF',[5])
    out.append(dict(case='TPLF ENBR',edition='el2-1.01',target_health=hp,accepted=accepted,after=r.snapshot()))
Path(__file__).with_name('targeted-native.json').write_text(json.dumps(out,indent=2))
print(json.dumps(out))
