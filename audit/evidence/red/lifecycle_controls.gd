extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var out=[]
 var orders=[["ALST","DELS"],["DELS","ALST"],["LSST","ALST","DELS"],["DELS","ALST","LSST"],["DELS","DELS","ALST"],["JYHD","BRMZ"],["BRMZ","JYHD"],["IMML","ORWR"],["IMML","IMML","IMML","SLWL"]]
 for edition in ["el1","el2"]:
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  for order in orders:
   var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":100,"channels":3,"hand":order.duplicate(),"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"TIWR"},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}]})
   var accepted=[]
   for card in order:accepted.append(d.cast(0,2 if card in ["ALST","DELS","LSST"] else -1))
   out.append({"edition":edition,"order":order,"accepted":accepted,"creatures":d.creatures,"grave":[d.heroes[0].grave,d.heroes[1].grave]})
 var f=FileAccess.open("res://../audit/evidence/red/lifecycle-controls-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print("LIFECYCLE CONTROLS ",out.size())
 quit()
