extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	for ed: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(ed,paths[ed]))
		for code: String in ["TIWK","BEQN","GRFG"]:
			var d := Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":60,"hand":[code,"TWST"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}]})
			assert(d.cast(0))
			print(JSON.stringify({"before":d.creatures,"bare":str(d._bare_stats(2))}))
			var ok := d.cast(0,2)
			print(JSON.stringify({"ed":ed,"case":"TWST_AURA","code":code,"accepted":ok,"health":d.heroes[0].health}))
		var d := Fixtures.build(p,{"rng":212,"heroes":[{"health":20,"maximum":20,"mana":30,"skills":{},"spec":"GTRL","level":20,"spec_level":20,"luck":0,"suppression":0},{"health":1,"maximum":20,"mana":30,"skills":{},"spec":"NONE","luck":0,"suppression":0}],"creatures":[{"card":"GRTN","owner":0}]})
		var ok := d.toggle_attack(2)
		ok = d.end_phase() and ok
		ok = d.end_phase() and ok
		print(JSON.stringify({"ed":ed,"case":"GTRL_OVERKILL","accepted":ok,"health":[d.heroes[0].health,d.heroes[1].health],"error":d.error}))
		if ed=="el2":
			d = Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":30,"hand":["LSST","LFGR","TWST"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}],"creatures":[{"card":"TIWR","owner":0}]})
			assert(d.cast(0,2))
			assert(d.cast(0,2))
			ok = d.cast(0,2)
			print(JSON.stringify({"ed":ed,"case":"TWST_GUARD","accepted":ok,"health":d.heroes[0].health,"creatures":d.creatures}))
	quit()
