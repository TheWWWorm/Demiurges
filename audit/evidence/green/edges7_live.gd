extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	for ed: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(ed,paths[ed]))
		var d := Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":30,"hand":["ENWO","WEAK","SFGS"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}],"creatures":[{"card":"MOBE","owner":0},{"card":"BEWR","owner":0}]})
		assert(d.cast(0))
		assert(d.cast(0,2))
		assert(d.cast(0))
		d.heroes[0].mana=0
		d.end_phase()
		if d.phase == d.Phase.DEFENCE: d.end_phase()
		print(JSON.stringify({"ed":ed,"case":"MOBE_END_DEATH","berserk":d.has_flag(3,"Berserk"),"after":d.creatures,"error":d.error}))
		d = Fixtures.build(p,{"rng":8,"heroes":[{"health":20,"maximum":20,"mana":2,"enchantments":["ETCH","MNTH","COPL","COPL"],"skills":{},"spec":"NONE","luck":0,"suppression":0},{"health":20,"maximum":20,"mana":30,"skills":{},"spec":"WRBD","level":20,"spec_level":20,"luck":0,"suppression":0}],"creatures":[{"card":"TNSA","owner":0},{"card":"SPFG","owner":1}]})
		d.attacker=1
		var ok := d.use_ability(3,"spores",2)
		print(JSON.stringify({"ed":ed,"case":"REGEN_PAYMENT_REENTRANT","accepted":ok,"health":[d.heroes[0].health,d.heroes[1].health],"mana":[d.heroes[0].mana,d.heroes[1].mana],"after":d.creatures,"rng":d.rng_state,"error":d.error}))
	quit()
