extends SceneTree
const Fixtures=preload("res://../tools/duel_fixtures.gd")
func _initialize():
 var p=ELProfile.new()
 if not p.mount("el2","C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"):quit(2);return
 var d=Fixtures.build(p,{"fixed":true,"heroes":[{"health":20,"mana":30,"hand":["RIOT","ZAPP","ZAPP","ZAPP"]},{"health":20,"mana":30,"enchantments":["PLWP"]}],"creatures":[{"card":"OUS2","owner":0},{"card":"OUD1","owner":1}]})
 var commands=[d.cast(0,3),d.cast(0,3),d.cast(0,3),d.cast(0,3)]
 var before={"weak_toughness":d.creatures[2].toughness,"weak_damage":d.creatures[2].damage,"strong_toughness":d.creatures[3].toughness,"strong_damage":d.creatures[3].damage}
 commands.append(d.end_phase())
 var out={"commands":commands,"before":before,"planes":{"weak":d.in_plane(2),"strong":d.in_plane(3)},"error":d.error}
 var f=FileAccess.open("res://../audit/evidence/white-artifacts/pale-warp-live.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(out,"  "));print(JSON.stringify(out));quit()
