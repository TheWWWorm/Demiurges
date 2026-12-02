extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	for edition: String in ["el1","el2"]:
		var p := ELProfile.new()
		assert(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/Etherlords" + (" II" if edition == "el2" else "")))
		var d := build_board(p,"plain")
		d._summon(0,"KBWR")
		d._summon(0,"KBGD")
		d.searching = false
		for i in [5,6]:
			d.creatures[i].sick = false
			assert(d.toggle_attack(i))
		var before := d.attacks.duplicate()
		var ok := d.toggle_attack(5)
		report.append({"edition":edition,"before":before,"accepted":ok,"error":d.error,"after":d.attacks.duplicate()})
	FileAccess.open(ROOT+"guard-retreat-live.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK GUARD RETREAT: ",report.size())
	quit()
