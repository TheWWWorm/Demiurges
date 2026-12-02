import sys,json
sys.path.insert(0,'/mnt/wsl/PHYSICALDRIVE0p2/home/llm2x/Documents/etherlords/inspection')
from verify_native_artifact_uses import Artifacts
for edition in ['el1','el2']:
 p=Artifacts(edition)
 name=next(k for k,v in p.rows.items() if v['SpellType']=='WNBL')
 p.prepare(name,'plain')
 used=p.use(0,0,[3]);before=p.snapshot()
 p.c.add_card(0,'CLSN');cleanse=p.cast(0,'CLSN',[])
 print(json.dumps({'edition':edition,'used':used,'cleanse':cleanse,'before':before,'after':p.snapshot()}),flush=True)
