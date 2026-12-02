extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var output=[]
 for edition in ["el1","el2"]:
  var p=ELProfile.new()
  assert(p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")))
  for modifier in ["WRBN","ENWO","WLLV","WLIF"]:
   for spell in ["CANV","PLMR"]:
    var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":50,"channels":3,"hand":[],"skills":{},"spec":"NONE"},{"health":20,"mana":50,"channels":3,"hand":[],"skills":{},"spec":"NONE"}],"creatures":[{"card":"TIWR","owner":0},{"card":"TIWR","owner":1},{"card":"GBAT","owner":1}]})
    var target=2
    if modifier in ["WLLV","WLIF"]:
     d._summon(0,modifier);target=5;d.creatures[target].sick=false
     assert(d.use_ability(target,"lava_power" if modifier=="WLLV" else "hellfire_health",-1,-1,3))
    else:
     d._give_card(0,modifier);assert(d.cast(0))
    for code in ["REDR","MNTH"]:
     d._give_card(0,code);assert(d.cast(0,target if code=="REDR" else -1))
    var before=d.creatures[target].duplicate(true)
    d.creatures[target].damage=d.creatures[target].toughness-1
    d.heroes[0].health=20;d.heroes[0].mana=50;d.heroes[1].health=20;d.heroes[1].mana=50
    d._give_card(0,spell);var accepted=d.cast(0,target)
    output.append({"edition":edition,"modifier":modifier,"spell":spell,"accepted":accepted,"before":{"power":before.power,"toughness":before.toughness},"health":[d.heroes[0].health,d.heroes[1].health]})
 FileAccess.open(get_script().resource_path.get_base_dir().path_join("retained-targets-after.json"),FileAccess.WRITE).store_string(JSON.stringify(output,"  "))
 print(JSON.stringify(output))
 quit()
