extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(2);return
 var out=[]
 for thorns in [false,true]:
  for direction in ["manifest","dissipate"]:
   var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30},{"health":20,"mana":30}],"creatures":[{"card":"TIWR","owner":0},{"card":"OUS1","owner":0}]})
   d.creatures[3].plane=direction=="manifest"
   if thorns:d._enchant("MNTH",0,0,ELCatalog.rule(p,"MNTH"))
   d._enchant("PRWR",0,0,ELCatalog.rule(p,"PRWR"))
   var ok=d.use_ability(3,"cruel",2) if direction=="manifest" else d.use_ability(3,"dissipate")
   out.append({"thorns":thorns,"direction":direction,"accepted":ok,"health":d.heroes[0].health,"mana":d.heroes[0].mana,"plane":d.in_plane(3),"error":d.error})
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/ward-thorns-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
