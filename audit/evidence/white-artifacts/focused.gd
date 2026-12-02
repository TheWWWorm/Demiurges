extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el1","C:/Program Files (x86)/Steam/steamapps/common/Etherlords"):quit(2);return
 var out=[]
 for code in ["ETAM","DMRD","WRBN","LNRD","RDIS","WNPZ","RDCM","RDDF"]:
  var d=Fixtures.build(p,{"rng":212,"fixed":true,"heroes":[{"health":20,"mana":30,"spec":"ETEN","spec_level":20,"luck":0,"suppression":0,"hand":["PRFY"]},{"health":20,"mana":30,"spec":"NONE","luck":0,"suppression":0}],"creatures":[{"card":"TIWR","owner":0},{"card":"TIWR","owner":1},{"card":"GBAT","owner":1}]})
  var name=""
  for k in p.table("Artefacts"):
   if p.table("Artefacts")[k].get("SpellType")==code:name=k;break
  d.heroes[0].artifacts=[{"name":name,"spell":code,"charges":10,"ready_round":0}]
  if code=="RDDF":d.attacker=1;d.phase=ELDuel.Phase.DEFENCE
  var used=d.use_artifact(0,0,3 if code in ["ETAM","RDIS","WNPZ","RDCM"] else -1)
  d.attacker=0;d.phase=ELDuel.Phase.ATTACK
  var holder=-1;var eid=-1
  for id in [0,1]+d.creatures.keys():
   for e in d.entity(id).enchantments:
    if e.card==code:holder=id;eid=e.id
  if code=="ETAM":d.heroes[0].hand=["CLSN"]
  var dispelled=d.cast(0) if code=="ETAM" else d.cast(0,holder,eid)
  out.append({"case":"ETEN artifact return","card":code,"artifact_used":used,"purified":dispelled,"hand":d.heroes[0].hand.duplicate(),"rule":ELCatalog.rule(p,code),"error":d.error})
 for code in ["WNMG","WNHR","RDKN"]:
  var d=Fixtures.build(p,{"fixed":true,"heroes":[{"mana":30,"hand":["GRUN"]},{"mana":30}],"creatures":[{"card":code,"owner":0}]})
  var back=d.cast(0)
  var held=d.heroes[0].hand.duplicate()
  var played=d.cast(0)
  out.append({"case":"artifact creature unsummon-recast","card":code,"unsummoned":back,"hand_before_recast":held,"recast":played,"error":d.error})
 for edition in ["el1","el2"]:
  var profile=ELProfile.new()
  profile.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II"))
  var d=Fixtures.build(profile,{"fixed":true,"heroes":[{"mana":30,"hand":["CLSN"]},{"mana":30}],"creatures":[{"card":"TIWR","owner":1}]})
  var name=""
  for k in profile.table("Artefacts"):
   if profile.table("Artefacts")[k].get("SpellType")=="WNBL":name=k;break
  d.heroes[0].artifacts=[{"name":name,"spell":"WNBL","charges":10,"ready_round":0}]
  var used=d.use_artifact(0,0,2)
  var before=[d.creatures[2].power,d.creatures[2].toughness]
  var cleaned=d.cast(0)
  out.append({"case":"WNBL mass dispel","edition":edition,"used":used,"cleanse":cleaned,"before":before,"after":[d.creatures[2].power,d.creatures[2].toughness],"error":d.error})
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/focused-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
