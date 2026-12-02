extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var out=[]
 for test in [["el1","TIQN","TIWR"],["el2","TIQN","TIWR"],["el1","TIWK","TIWR"],["el1","BEQN","BEWR"],["el2","BEQN","BEWR"],["el1","GRFG","GIFG"],["el2","GRFG","GIFG"]]:
  var edition=test[0];var source=test[1];var recipient=test[2]
  var p=ELProfile.new()
  if not p.mount(edition,"C:/Program Files (x86)/Steam/steamapps/common/"+("Etherlords" if edition=="el1" else "Etherlords II")):quit(1);return
  for linked in [false,true]:
   var hand=[source,"WTLK","RIFT"] if linked else [source,"RIFT"]
   var creatures=[{"owner":0,"card":"TIWR"},{"owner":1,"card":"TIWR"},{"owner":1,"card":"GBAT"}]
   if recipient!="TIWR":creatures.append({"owner":0,"card":recipient})
   var victim=2 if recipient=="TIWR" else 5
   var target=5 if recipient=="TIWR" else 6
   var d=Fixtures.build(p,{"heroes":[{"health":20,"mana":100,"channels":3,"hand":hand,"skills":{},"spec":"NONE"},{"health":20,"mana":100,"channels":3,"skills":{},"spec":"NONE"}],"creatures":creatures})
   var damage=d.creatures[victim].toughness
   var summoned=d.cast(0)
   var enchanted=d.cast(0,target) if linked else true
   d.creatures[victim].damage=damage
   d.heroes[0].mana=30;d.heroes[0].health=20
   var accepted=d.cast(0,target)
   out.append({"edition":edition,"source":source,"recipient":recipient,"victim":victim,"linked":linked,"summoned":summoned,"enchanted":enchanted,"accepted":accepted,"hand":d.heroes[0].hand,"grave":[d.heroes[0].grave,d.heroes[1].grave],"creatures":d.creatures,"history":d.history})
 var f=FileAccess.open("res://../audit/evidence/red/aura-revival-live.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 print("AURA REVIVAL ",out.size())
 quit()
