extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	for ed: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(ed,paths[ed]))
		if ed=="el1":
			var d := Fixtures.build(p,{"heroes":[{"health":5,"maximum":20,"mana":30,"hand":["HEAL"],"enchantments":["MNTH"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}]})
			var ok := d.cast(0,-1,-1,10)
			print(JSON.stringify({"ed":ed,"case":"HEAL_MNTH","accepted":ok,"health":d.heroes[0].health,"mana":d.heroes[0].mana,"winner":d.winner}))
		for stolen: bool in [false,true]:
			var d := Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":50,"hand":["CHCM","TWST","BEWR"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}],"creatures":[{"card":"MOBE","owner":1 if stolen else 0},{"card":"BEWR","owner":0},{"card":"BEWR","owner":1}]})
			var ok := true
			if stolen: ok = d.cast(0,2)
			ok = d.cast(d.heroes[0].hand.find("TWST"),2) and ok
			ok = d.cast(d.heroes[0].hand.find("BEWR")) and ok
			var flags := {}
			for c: Dictionary in d.creatures.values(): flags[str(c.id)] = {"owner":c.owner,"berserk":d.has_flag(c.id,"Berserk")}
			print(JSON.stringify({"ed":ed,"case":"MOBE_STOLEN" if stolen else "MOBE_NEW_BEE","accepted":ok,"flags":flags}))
	quit()
