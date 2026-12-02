extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	for ed: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(ed,paths[ed]))
		var d := Fixtures.build(p,{"rng":8,"heroes":[{"health":20,"maximum":20,"mana":30,"hand":["ZAPP"],"skills":{},"spec":"GFNR","level":20,"spec_level":20,"luck":0,"suppression":0},{"health":20,"mana":30,"skills":{},"spec":"NONE","luck":0,"suppression":0,"enchantments":["FTDS"]}],"creatures":[{"card":"SPFG","owner":0,"damage":1},{"card":"SPFG","owner":0}]})
		assert(d.cast(0,2))
		var mid := d.creatures.duplicate(true)
		var mid_rng := d.rng_state
		var ok := d.use_ability(3,"spores",1)
		print(JSON.stringify({"ed":ed,"case":"FTDS_GFNR_RNG","accepted":ok,"mid":mid,"mid_rng":mid_rng,"after":d.creatures,"rng":d.rng_state,"error":d.error}))
	quit()
