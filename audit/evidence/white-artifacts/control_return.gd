extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(2);return
 var out=[]
 for code in ["CTMN","SWMN","RZMN","TIWR"]:
  var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30,"hand":["CHCM","PRFY"]},{"health":20,"mana":30}],"creatures":[{"card":code,"owner":1}]})
  assert(d.cast(0,2));d.creatures[2].sick=false;d.creatures[2].resting=false
  var eid=d.creatures[2].enchantments[0].id
  d.attacker=1;d.heroes[1].hand=["PRFY"];d.heroes[1].hand_slots=[-1]
  var ok=d.cast(0,2,eid)
  var attacked=d.toggle_attack(2)
  out.append({"card":code,"accepted":ok,"attack_accepted":attacked,"table_flags":p.table("CombatCreatures")[code].get("Flags",[]),"owner":d.creatures[2].owner,"sick":d.creatures[2].sick,"resting":d.creatures[2].resting,"error":d.error})
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/control-return-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
