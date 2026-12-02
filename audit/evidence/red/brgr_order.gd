extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(1);return
 var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"hand":["BRGR"],"grave":["STRT"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"grave":["GBAT"],"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"TIWR"},{"owner":1,"card":"WKHR","damage":6,"enchantments":["REDR"]}]})
 var ok=d.cast(0)
 var out={"accepted":ok,"health":[d.heroes[0].health,d.heroes[1].health],"grave":[d.heroes[0].grave,d.heroes[1].grave],"creatures":d.creatures,"history":d.history}
 var f=FileAccess.open("res://../audit/evidence/red/brgr-order-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print(JSON.stringify(out))
 quit()
