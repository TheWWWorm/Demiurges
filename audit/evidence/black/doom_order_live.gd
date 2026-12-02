extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	for edition: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/Etherlords" + (" II" if edition == "el2" else "")))
		for reverse: bool in [false,true]:
			var d := build_board(p,"plain")
			d._summon(0,"FMFI")
			d._summon(1,"SLWL")
			d._summon(1,"SLWL")
			for id in [5,6,7]: d.creatures[id].sick = false
			d.heroes[0].mana = 0
			d.heroes[1].spec = "RWSW"
			d.heroes[1].level = 20
			d.heroes[1].spec_level = 20
			d.rng_state = 212
			var order: Array = [5,2] if reverse else [2,5]
			for id in order: assert(d.toggle_attack(id))
			assert(d.end_phase())
			assert(d.assign_block(6,2))
			assert(d.assign_block(7,5))
			var before := snapshot(d)
			assert(d.end_phase())
			report.append({"edition":edition,"reverse":reverse,"attacks":order,"before":before,"after":snapshot(d)})
	FileAccess.open(ROOT+"doom-order-live.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK DOOM ORDER: ",report.size())
	quit()
