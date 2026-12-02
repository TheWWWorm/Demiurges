extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(2);return
 var out=[]
 for code in ["OSJ1","OSJ2","OSJ3"]:
  for key in ["cryptic","courtesy","dissipate"]:
   var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30,"hand":["OST"+code.substr(3)]},{"health":20,"mana":30}],"creatures":[{"card":"TIWR","owner":0},{"card":"TIWR","owner":1},{"card":"GBAT","owner":1}]})
   assert(d.cast(0))
   var side=1 if code=="OSJ3" else 0
   d.attacker=side;d.heroes[side].hand=["ZAPP"];d.heroes[side].hand_slots=[-1]
   if not d.cast(0,1):
    print("TRIGGER FAILED ",code," ",key," ",d.error," phase ",d.phase," side ",d.active_side());quit(3);return
   var id=-1
   for c in d.creatures.values():
    if c.card==code:id=c.id
   assert(id>=2)
   d.attacker=0;d.creatures[id].sick=false;d.creatures[id].resting=false;d.heroes[0].mana=30
   if code=="OSJ1":assert(d.use_ability(id,"dissipate"))
   d.heroes[0].hand=["ZAPP"];d.heroes[0].hand_slots=[-1]
   if key=="dissipate":
    assert(d.use_ability(id,"cryptic"))
    d.creatures[id].resting=false
   if key=="courtesy":d.creatures[id].resting=false
   var before=compact(d,id)
   var ok=d.use_ability(id,key)
   out.append({"case":"generated jammer ability","card":code,"ability":key,"accepted":ok,"before":before,"after":compact(d,id),"error":d.error})
 for ward in ["none","LSWR","GSWR"]:
  var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30,"hand":[]},{"health":20,"mana":30}],"creatures":[{"card":"TIWR","owner":0},{"card":"TIWR","owner":1},{"card":"GBAT","owner":1}]})
  if ward!="none":
   d.heroes[0].hand=[ward];d.heroes[0].hand_slots=[-1];assert(d.cast(0,1 if ward=="LSWR" else -1))
  d.heroes[0].hand=["OST3"];d.heroes[0].hand_slots=[-1];assert(d.cast(0))
  d.attacker=1;d.heroes[1].mana=30;d.heroes[1].hand=["ZAPP"];d.heroes[1].hand_slots=[-1]
  var ok=d.cast(0,0)
  var jammer=[]
  for c in d.creatures.values():
   if c.card=="OSJ3":jammer=[c.power,c.toughness]
  out.append({"case":"Redeemer paid ward","ward":ward,"accepted":ok,"ether_spent":30-d.heroes[1].mana,"jammer":jammer,"error":d.error})
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/last-batch-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
func compact(d,id):
 var c=d.creatures.get(id,{})
 return {"exists":not c.is_empty(),"plane":d.in_plane(id),"power":c.get("power",0),"toughness":c.get("toughness",0),"hand":[d.heroes[0].hand.size(),d.heroes[1].hand.size()],"mana":[d.heroes[0].mana,d.heroes[1].mana],"grave":[d.heroes[0].grave.duplicate(),d.heroes[1].grave.duplicate()]}
