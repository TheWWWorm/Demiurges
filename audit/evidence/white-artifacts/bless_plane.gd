extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(2);return
 var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30},{"health":20,"mana":30}],"creatures":[{"card":"OUS1","owner":0}]})
 var name=""
 for k in p.table("Artefacts"):
  if p.table("Artefacts")[k].get("SpellType")=="WNBL":name=k;break
 d.heroes[0].artifacts=[{"name":name,"spell":"WNBL","charges":10,"ready_round":0}]
 assert(d.use_artifact(0,0,2))
 var before=[d.creatures[2].power,d.creatures[2].toughness]
 var ok=d.use_ability(2,"dissipate")
 var out={"accepted":ok,"before":before,"after":[d.creatures[2].power,d.creatures[2].toughness],"plane":d.in_plane(2),"error":d.error}
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/bless-plane-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
