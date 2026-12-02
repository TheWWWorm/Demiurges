extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	var p := ELProfile.new()
	assert(p.mount("el2",paths.el2))
	var d := Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":30,"hand":["LFGR","FRNT"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}],"creatures":[{"card":"OUS1","owner":0}]})
	assert(d.cast(0,2))
	assert(d.use_ability(2,"dissipate"))
	var before := d.creatures.duplicate(true)
	var ok := d.cast(0)
	print(JSON.stringify({"case":"PLANE_GUARD_FRNT","accepted":ok,"before":before,"after":d.creatures,"error":d.error}))
	quit()
