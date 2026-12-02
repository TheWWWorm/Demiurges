extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	for ed: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(ed,paths[ed]))
		var d := Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":30,"hand":["BLSS","PALN"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}],"creatures":[{"card":"CAFG","owner":0}]})
		assert(d.cast(0,2))
		assert(d.cast(0,2))
		var ok := d.use_ability(2,"spores",2)
		print(JSON.stringify({"ed":ed,"case":"CAFG_SELF_PAIN","accepted":ok,"health":d.heroes[0].health,"alive":d.creatures.has(2),"error":d.error}))
		for code: String in ["TIWK","BEQN","GRFG"]:
			d = Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":60,"hand":[code,"TRAD"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}]})
			assert(d.cast(0))
			ok = d.cast(0,2,2)
			print(JSON.stringify({"ed":ed,"case":"TRAD_SELF_AURA","code":code,"accepted":ok,"health":d.heroes[0].health}))
	quit()
