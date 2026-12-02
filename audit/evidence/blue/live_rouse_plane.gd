extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var output: Array = []
func _initialize() -> void:
	var p := ELProfile.new()
	assert(p.mount("el2", "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"))
	var d := Fixtures.build(p, {"heroes": [{"mana": 30, "hand": ["OEXC", "OEXC"], "skills": {}, "spec": "NONE"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "SHSP", "owner": 0}, {"card": "WRSP", "owner": 0, "resting": true}]})
	d._summon(0, "SMFX")
	assert(d.cast(0))
	assert(d.cast(0))
	var key: String = d.abilities(0)[0].key
	snap(d, "prepared", true)
	snap(d, "transfer in", d.use_ability(0, key, 4, 3))
	snap(d, "rouse", d.use_ability(2, "rouse"))
	snap(d, "transfer out", d.use_ability(0, d.abilities(0)[1].key, 3, 4))
	snap(d, "attack", d.toggle_attack(3))
	var f := FileAccess.open("res://../build/audit-full/blue/live-rouse-plane.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(output, "\t"))
	print(JSON.stringify(output))
	quit()
func snap(d: ELDuel, step: String, ok: bool) -> void:
	output.append({"step": step, "accepted": ok, "plane": d.in_plane(3), "tapped": d.creatures[3].resting, "attacking": d.attacks.has(3), "error": d.error})
