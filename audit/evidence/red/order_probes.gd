extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var output=[]
 for edition in ["el1","el2"]:
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"enchantments":["MNTH"],"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"WLIF","damage":9,"enchantments":["REDR"]}]})
  var ok=d.use_ability(2,"hellfire_health",-1,-1,1)
  output.append({"edition":edition,"accepted":ok,"mana":d.heroes[0].mana,"creatures":d.creatures,"grave":d.heroes[0].grave,"history":d.history})
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(1);return
 for stasis in [false,true]:
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":5,"channels":3,"skills":{},"spec":"NONE"},{"health":20,"mana":5,"channels":3,"enchantments":["STSI"] if stasis else [],"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"ORSH"},{"owner":1,"card":"TIWR","enchantments":["LSST"]}]})
  var key=d.abilities(2)[0].key
  var ok=d.use_ability(2,key,3,d.creatures[3].enchantments[0].id)
  output.append({"edition":"el2","card":"ORSH","stasis":stasis,"accepted":ok,"channels":d.heroes[0].channels,"target":d.creatures[3],"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/order-probes-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(output,"  "))
 print("RED ORDER PROBES ",output.size())
 quit()
