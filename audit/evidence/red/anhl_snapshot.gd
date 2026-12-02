extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(1);return
 var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"hand":["ANHL"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"enchantments":["MNTH"],"skills":{},"spec":"NONE"}],"creatures":[{"owner":0,"card":"TIWR"},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"},{"owner":0,"card":"WLIF","damage":5,"enchantments":["REDR"]}]})
 var ok=d.cast(0)
 var out={"accepted":ok,"health":[d.heroes[0].health,d.heroes[1].health],"mana":[d.heroes[0].mana,d.heroes[1].mana],"creatures":d.creatures,"history":d.history}
 var f=FileAccess.open("res://../audit/evidence/red/anhl-snapshot-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print(out.health)
 quit()
