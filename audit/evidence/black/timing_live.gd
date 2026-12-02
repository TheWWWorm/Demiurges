extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/Etherlords" + (" II" if edition == "el2" else "")))
		for enfl: bool in [false,true]:
			var d := build_board(p,"plain")
			assert(d.toggle_attack(2))
			if enfl:
				d._give_card(0,"ENFL")
				assert(d.cast(0,2))
			var before := snapshot(d)
			var before_attacks := d.attacks.duplicate()
			var ok := d.toggle_attack(2)
			report.append({"case":"retreat","edition":edition,"enfl":enfl,"before":before,"before_attacks":before_attacks,"accepted":ok,"error":d.error,"after":snapshot(d),"after_attacks":d.attacks.duplicate()})
		for card: String in ["SMVL","BGVL"]:
			for enchant: String in ["","SLRP","ENBR","LFGR"]:
				if edition == "el1" and enchant in ["ENBR","LFGR"]: continue
				var d := build_board(p,"plain")
				d._summon(0,card)
				d.creatures[5].sick = false
				if not enchant.is_empty():
					d._give_card(0,enchant)
					assert(d.cast(0,5))
				var before := snapshot(d)
				assert(d.end_phase())
				report.append({"case":"Fatalism","edition":edition,"card":card,"enchant":enchant,"before":before,"after":snapshot(d)})
	FileAccess.open(ROOT + "timing-live.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK TIMING: ",report.size())
	quit()
