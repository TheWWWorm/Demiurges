extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(2);return
 var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30},{"health":20,"mana":30}],"creatures":[{"card":"TIWR","owner":0},{"card":"TIWR","owner":1},{"card":"GBAT","owner":1},{"card":"OUS1","owner":1},{"card":"OUS2","owner":0},{"card":"OUS3","owner":1}]})
 for id in [5,6,7]:d.creatures[id].plane=true
 d.attacker=1;assert(d.use_ability(5,"cruel",3));d.attacker=0
 for card in ["PRGD","CHCM"]:
  d.heroes[0].hand=[card];d.heroes[0].hand_slots=[-1];assert(d.cast(0,5))
 d.creatures[5].sick=false;d.creatures[5].resting=false
 assert(d.use_ability(5,"dissipate"));d.attacker=1
 var before=compact(d);var ok=d.use_ability(5,"cruel",4)
 var out={"accepted":ok,"before":before,"after":compact(d),"error":d.error}
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/beacon-control-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
func compact(d):
 var out={}
 for id in [5,6,7]:out[id]={"owner":d.creatures[id].owner,"plane":d.in_plane(id),"card":d.creatures[id].card}
 return out
