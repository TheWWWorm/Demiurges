extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var out=[]
 for edition in ["el1","el2"]:
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"hand":["DSIG"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"enchantments":["MNTH"],"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"WLIF","enchantments":["REDR"]},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}]})
  var ok=d.cast(0,2)
  out.append({"edition":edition,"accepted":ok,"mana":d.heroes[0].mana,"health":d.heroes[0].health,"grave":d.heroes[0].grave,"creatures":d.creatures,"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/dsig-payment-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print("DSIG PAYMENT ",out.size())
 quit()
