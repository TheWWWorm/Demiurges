extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var out=[]
 for test in [["el1","UNSM"],["el2","UNSM"],["el1","GRUN"],["el2","GRUN"]]:
  var edition=test[0];var route=test[1]
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":100,"channels":3,"hand":["WKHR",route],"skills":{},"spec":"NONE"},{"health":20,"mana":100,"channels":3,"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"TIWR"},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}]})
  var summoned=d.cast(0)
  d.heroes[0].mana=30
  var accepted=d.cast(0,5 if route=="UNSM" else -1)
  out.append({"edition":edition,"route":route,"summoned":summoned,"accepted":accepted,"hand":[d.heroes[0].hand,d.heroes[1].hand],"grave":[d.heroes[0].grave,d.heroes[1].grave],"creatures":d.creatures,"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/horror-unsummon-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print("HORROR UNSUMMON ",out.size())
 quit()
