extends "res://../tools/global_spells_effects_check.gd"
## Castle controls and exchanging cards on the two original spellbook grids.
func _run() -> void:
	await process_frame
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	profile = ELProfile.new()
	if paths is not Dictionary or not paths.has("el1") or not profile.mount("el1", paths.el1) or not _world():
		quit(1)
		return
	var hud := ELAdventureHud.new()
	root.add_child(hud)
	check(hud.build(state), "HUD builds")
	var castle := ELGlobalSpellsView.new()
	castle.hud = hud
	root.add_child(castle)
	castle.build(state, a)
	check(castle.selected_code().ends_with("WR"), "castle opens on Recruit " + castle.selected_code())
	var button := InputEventMouseButton.new()
	button.position = castle.cell(0, 1).get_center()
	button.pressed = true
	button.button_index = MOUSE_BUTTON_WHEEL_DOWN
	castle.scrolls[0] = 0
	castle.sheet._gui_input(button)
	check(castle.scrolls[0] == 1, "wheel scrolls available spells")
	button.button_index = MOUSE_BUTTON_LEFT
	castle.sheet._gui_input(button)
	check(castle.picks[0] == 2 and castle.pressed_cell == [0, 2], "pressed card selected")
	button.pressed = false
	castle.sheet._gui_input(button)
	check(castle.pressed_cell.is_empty() and castle.picks[0] == 2, "release keeps selection")
	check(ELAudio.sound(profile, "Buttons/CardTurn.wav") != null, "card sound loads")
	castle.free()
	var first := _hero(a)
	var second := _hero(a)
	var ids: Array[int] = [first.uid, second.uid]
	var codes: Array = profile.table("CombatSpells").keys().filter(func(code: String): return ELFirstResearch._takeable(profile, code) and ELSpellInventory.allows(profile, first, code))
	for i in 2:
		var actor := state.object(ids[i])
		ELSpellInventory.add(profile, actor, codes[i])
		ELSpellInventory.equip(profile, actor, codes[i], 0, 0)
		actor.rune_uses[0] = i + 2
	var screen := ELHeroScreenView.new()
	root.add_child(screen)
	screen.build(director, hud, ids, true)
	screen.press(Vector2(50, 408))
	screen.dragging = true
	screen.release(Vector2(367, 408))
	check(first.cards[0] == codes[1] and second.cards[0] == codes[0] and first.rune_uses[0] == 3 and second.rune_uses[0] == 2, "drag swaps both spells with runes")
	ELSpellInventory.add(profile, first, codes[0])
	var result := ELHeroExchange.trade_spell(director, first.uid, 0, second.uid, 0, a)
	check(result.is_empty() and first.cards[0] == codes[0] and second.cards[0] == codes[1], "the return side can trade a duplicate over a reserve copy")
	screen.free()
	hud.free()
	state.close()
	print("CASTLE AND EXCHANGE: ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)
