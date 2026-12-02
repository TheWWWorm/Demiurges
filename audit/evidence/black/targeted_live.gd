extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/Etherlords" + (" II" if edition == "el2" else "")))
		profiles[edition] = p
	for target_hp in [20,1]:
		var d := build_board(profiles.el2, "plain")
		d.heroes[0].health = 10
		d.heroes[1].health = target_hp
		d.attacker = 1
		d._give_card(1, "ENBR")
		assert(d.cast(0, 1))
		d.attacker = 0
		d._give_card(0, "TPLF")
		var accepted := d.cast(0, -1, -1, 5)
		report.append({"case":"TPLF ENBR", "target_health":target_hp,"accepted":accepted,"after":snapshot(d)})
	FileAccess.open(ROOT + "targeted-live.json", FileAccess.WRITE).store_string(JSON.stringify(report, "\t"))
	print(JSON.stringify(report))
	quit()
