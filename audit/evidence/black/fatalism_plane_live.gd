extends "res://../audit/evidence/black/focused_base.gd"

func _initialize() -> void:
	var p := ELProfile.new()
	assert(p.mount("el2", "C:/Program Files (x86)/Steam/steamapps/common/Etherlords II"))
	for card: String in ["SMVL","BGVL"]:
		var d := build_board(p,"plain")
		d._summon(0,card)
		d._summon(0,"SMFX")
		for i in [5,6]:d.creatures[i].sick = false
		d._give_card(0,"OEXC")
		assert(d.cast(0))
		var before := snapshot(d)
		var key: String = d.abilities(0)[0].key
		var ok := d.use_ability(0,key,6,5)
		assert(ok)
		var transferred := snapshot(d)
		var in_plane := d.in_plane(5)
		assert(in_plane)
		assert(d.end_phase())
		report.append({"edition":"el2","card":card,"before":before,"accepted":ok,"transferred":transferred,"velos_plane":in_plane,"after":snapshot(d),"alive_after":d.creatures.has(5)})
	FileAccess.open(ROOT+"fatalism-plane-live.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("BLACK FATALISM PLANE: ",report.size())
	quit()
