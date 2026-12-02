extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var output=[]
 for edition in ["el1","el2"]:
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"skills":{},"spec":"RBTD","spec_level":20,"level":20,"luck":0,"suppression":0},{"health":1,"maximum":20,"mana":30,"channels":3,"skills":{},"spec":"NONE","luck":0,"suppression":0}],"creatures":[{"owner":0,"card":"GBAT"}]})
  d.rng_state=212
  d.toggle_attack(2);d.end_phase();d.end_phase()
  output.append({"case":"RBTD","edition":edition,"health":[d.heroes[0].health,d.heroes[1].health],"history":d.history})
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(1);return
 var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":30,"channels":3,"hand":["BATT","BASO","CLIG"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"channels":3,"hand":["WEAK"],"skills":{},"spec":"NONE"}]})
 var summon=d.cast(0);var baso=d.cast(0)
 d.heroes[0].deck=["STRT"];d.heroes[0].spell_uses=[1];d.heroes[1].deck=[];d.heroes[1].spell_uses=[];d.setup.puzzle_fixed_hands=false
 var shot=d.cast(0,2)
 output.append({"case":"BATT/BASO/WEAK","accepted":[summon,baso,shot],"hand":[d.heroes[0].hand,d.heroes[1].hand],"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/rbtd-batt-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(output,"  "))
 print("RED RB/BATT ",output.size())
 quit()

