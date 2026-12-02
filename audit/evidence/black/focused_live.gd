extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/Etherlords" + (" II" if edition == "el2" else "")))
		profiles[edition] = p
		for cards: Array in [["GBAT","TIWR"],["TIWR","GBAT"]]:
			var d := build_board(p, "plain")
			for card: String in cards:
				d._summon(0,card)
				d._kill(d.next_id-1)
			d._give_card(0,"JRRG")
			var before := snapshot(d)
			var ok := d.cast(0)
			report.append({"case":"JRRG","edition":edition,"cards":cards,"before":before,"accepted":ok,"after":snapshot(d),"hand_codes":d.heroes[0].hand.duplicate()})
		for card: String in ["FMFI","MLFI"]:
			var d := build_board(p,"plain")
			d._summon(0,card)
			d.creatures[5].sick = false
			d.heroes[0].spec = "BFGL"
			d.heroes[0].level = 20
			d.heroes[0].spec_level = 20
			d.heroes[1].health = 1
			d.rng_state = 212
			var before := snapshot(d)
			assert(d.toggle_attack(5))
			assert(d.end_phase())
			var ok := d.end_phase()
			report.append({"case":"BFGL","edition":edition,"card":card,"before":before,"accepted":ok,"after":snapshot(d)})
	for card: String in ["SMVL","BGVL"]:
		var d := build_board(profiles.el2,"plain")
		d._summon(0,card)
		d.creatures[5].sick = false
		d._summon(1,"STAB")
		d.creatures[6].sick = false
		d._give_card(0,"LFGR")
		assert(d.cast(0,5))
		var before := snapshot(d)
		assert(d.toggle_attack(5))
		assert(d.end_phase())
		assert(d.assign_block(6,5))
		var ok := d.end_phase()
		report.append({"case":"LFGR Velos","edition":"el2","card":card,"before":before,"accepted":ok,"after":snapshot(d)})
	FileAccess.open(ROOT + "focused-live.json", FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK FOCUSED: ",report.size())
	quit()
