extends SceneTree
const Fixtures := preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://../audit/evidence/green/profiles.json"))
	for ed: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(ed,paths[ed]))
		var worn := ["SPLK","SPWB","SPWB","SPWB"]
		for i in (5 if ed=="el1" else 3): worn.append("MNTH")
		var d := Fixtures.build(p,{"heroes":[{"health":3 if ed=="el1" else 5,"maximum":20,"mana":30,"channels":3,"enchantments":worn,"skills":{},"spec":"NONE"},{"health":20,"mana":30,"skills":{},"spec":"NONE"}],"creatures":[{"card":"TIWR","owner":0}]})
		var key := ""
		for a: Dictionary in d.abilities(0):
			if a.get("enchantment_card","")=="SPLK": key=a.key
		var ok := d.use_ability(0,key,2)
		print(JSON.stringify({"ed":ed,"case":"SPLK_ORDER","key":key,"accepted":ok,"health":d.heroes[0].health,"mana":d.heroes[0].mana,"channels":d.heroes[0].channels,"error":d.error}))
		if ed=="el1":
			for origin in [0,1]:
				d = Fixtures.build(p,{"heroes":[{"health":20,"maximum":20,"mana":30,"hand":["CHCM","ZAPP"],"enchantments":["FTDS"],"skills":{},"spec":"NONE"},{"health":20,"mana":30,"hand":["CHCM"],"skills":{},"spec":"NONE"}],"creatures":[{"card":"TNSA","owner":origin}]})
				d.attacker=1-origin
				ok = d.cast(0,2)
				d.attacker=0
				ok=d.cast(d.heroes[0].hand.find("ZAPP"),2) and ok
				print(JSON.stringify({"ed":ed,"case":"FTDS_CONTROL","origin":origin,"owner":1-origin,"accepted":ok,"alive":d.creatures.has(2),"mana":[d.heroes[0].mana,d.heroes[1].mana]}))
	quit()
