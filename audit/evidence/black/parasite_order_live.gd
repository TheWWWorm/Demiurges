extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	var p := ELProfile.new()
	assert(p.mount("el2", "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"))
	for parasite_first: bool in [false,true]:
		var d := build_board(p,"plain")
		if parasite_first:d._summon(0,"IRMZ")
		d._give_card(0,"ENVM")
		assert(d.cast(0,0))
		if not parasite_first:d._summon(0,"IRMZ")
		d._give_card(0,"LFGR")
		assert(d.cast(0,0))
		var before := snapshot(d)
		assert(d.end_phase())
		report.append({"edition":"el2","parasite_first":parasite_first,"before":before,"after":snapshot(d)})
	FileAccess.open(ROOT+"parasite-order-live.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK PARASITE ORDER: ",report.size())
	quit()
