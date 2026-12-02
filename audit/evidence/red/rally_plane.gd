extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(1);return
 var out=[]
 for plane in [false,true]:
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"enchantments":["OEXC"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"KBEL"},{"owner":0,"card":"KBSH","resting":true},{"owner":0,"card":"STRT"}]})
  if plane:d.plane_change(3,true)
  var accepted=d.use_ability(2,"rally")
  var after_rally=d.creatures[3].duplicate(true)
  var exchange=true
  if plane:
   for ability in d.abilities(0):
    if ability.get("effect","")=="recycle":exchange=d.use_ability(0,ability.key,3,4);break
  var sting=d.use_ability(3,"sting",1)
  out.append({"plane":plane,"rally_accepted":accepted,"after_rally":after_rally,"exchange_accepted":exchange,"sting_accepted":sting,"enemy_health":d.heroes[1].health,"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/rally-plane-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print("RALLY PLANE ",out.size())
 quit()
