extends SceneTree
const Fixtures = preload("res://../tools/duel_fixtures.gd")
func _initialize() -> void:
	for edition in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")))
		var d := Fixtures.build(p, {"heroes":[{"hand":["FLIC"],"mana":50,"health":20,"enchantments":["MNTH"]},{"hand":[],"mana":50,"health":20}],"creatures":[{"owner":0,"card":"TIWR","enchantments":["REDR"]}]})
		var selected := int(d.creatures[2].enchantments[0].id)
		var accepted := d.cast(0,2,selected)
		print(JSON.stringify({"edition":edition,"accepted":accepted,"mana":d.heroes[0].mana,"health":d.heroes[0].health,"grave":d.heroes[0].grave,"hand":d.heroes[0].hand}))
	quit()
