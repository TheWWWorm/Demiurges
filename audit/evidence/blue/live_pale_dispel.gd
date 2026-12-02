extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void:
	var p := ELProfile.new()
	assert(p.mount("el2", "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"))
	var output: Array = []
	for route: String in ["CLNP", "PRFY", "FLIC", "WHAS", "CLSN", "DECN"]:
		var d := Fixtures.build(p, {"heroes": [{"mana": 40, "hand": ["OEXC","SHSK","COMT",route], "skills": {}, "spec": "NONE"}, {"mana": 30, "hand": [], "skills": {}, "spec": "NONE"}], "creatures": [{"card": "TIWR", "owner": 0}]})
		d._summon(0,"SMFX")
		d._summon(0,"STRT")
		assert(d.cast(0))
		assert(d.use_ability(0,d.abilities(0)[0].key,3,2))
		assert(d.cast(0,3))
		assert(d.cast(0,3,-1,4))
		var before: Dictionary = d.creatures[3].duplicate(true)
		var eid: int = d.creatures[3].enchantments.filter(func(e: Dictionary): return e.card == "SHSK")[0].id
		var ok := d.cast(0,4 if route == "WHAS" else 3 if route in ["CLNP","PRFY","FLIC"] else -1,eid if route in ["CLNP","PRFY","FLIC","WHAS"] else -1)
		output.append({"route":route,"accepted":ok,"before":before,"after":d.creatures.get(3,{}).duplicate(true),"grave":d.heroes[0].grave.duplicate(),"error":d.error})
	FileAccess.open("res://../build/audit-full/blue/live-pale-dispel.json",FileAccess.WRITE).store_string(JSON.stringify(output,"\t"))
	print(JSON.stringify(output))
	quit()
