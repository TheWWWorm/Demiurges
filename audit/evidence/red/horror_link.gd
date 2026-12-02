extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var out=[]
 for edition in ["el1","el2"]:
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":100,"channels":3,"hand":["WKHR","WTLK","RIFT"],"skills":{},"spec":"NONE"},{"health":20,"mana":100,"channels":3,"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"TIWR"},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}]})
  var summon=d.cast(0)
  var linked=d.cast(0,5)
  for h in d.heroes:h.health=20;h.mana=30
  var ok=d.cast(0,5)
  out.append({"edition":edition,"summon":summon,"linked":linked,"accepted":ok,"mana":d.heroes[0].mana,"health":d.heroes[0].health,"grave":[d.heroes[0].grave,d.heroes[1].grave],"creatures":d.creatures,"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/horror-link-order-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print("HORROR LINK ",out.size())
 quit()
