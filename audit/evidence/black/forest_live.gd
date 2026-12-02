extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	for edition: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/Etherlords" + (" II" if edition == "el2" else "")))
		for after: bool in [false,true]:
			var d := build_board(p,"plain")
			d.attacker = 1
			d._give_card(1,"DNFR")
			assert(d.cast(0))
			d.attacker = 0
			d._summon(0,"GBAT")
			d.creatures[5].sick = false
			if after: assert(d.toggle_attack(5))
			for i in 2:
				d._give_card(0,"FAIL")
				assert(d.cast(0,5))
			var declare = null if after else d.toggle_attack(5)
			var before := snapshot(d)
			var assigned := d.attacks.has(5)
			assert(d.end_phase())
			if d.phase == ELDuel.Phase.DEFENCE: assert(d.end_phase())
			report.append({"edition":edition,"after_declaration":after,"declare":declare,"assigned":assigned,"before":before,"after":snapshot(d)})
	FileAccess.open(ROOT+"forest-live.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK FOREST: ",report.size())
	quit()
