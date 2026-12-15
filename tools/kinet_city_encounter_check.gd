extends SceneTree
## Exercise the shipped scenario's arena hook through actual duel setup.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	var profile := ELProfile.new()
	if paths is not Dictionary or not paths.has("el2") or not profile.mount("el2", paths.el2):
		print("SKIP: Etherlords II files required")
		quit()
		return
	var map := ELAdventureMap.new()
	var state := ELAdventureSession.new()
	var director := ELAdventureDirector.new()
	if not map.load_map(profile, "e2mission33") or not state.start(map, 1) or not director.build(state) or not state.hook("Hook_OnStep"):
		push_error(map.error + state.error + director.error)
		quit(1)
		return
	var hero := 12298
	var failures := 0
	for guard in [12523, 12524, 12525, 12529]:
		for pair in [[hero, guard], [guard, hero]]:
			var encounter := ELAdventureEncounter.new()
			if not encounter.prepare(state, pair[0], pair[1]) or encounter.battle == null or encounter.battle.setup.arena != "KinetsCity.001":
				push_error("Missing Kinet city for %s: %s" % [pair, encounter.error])
				failures += 1
	var remote := ELAdventureEncounter.new()
	remote.remote = true
	if not remote.prepare(state, hero, 12523) or remote.battle.setup.arena != "Ether.001":
		push_error("Remote battles must retain the Ether arena")
		failures += 1
	if ELAdventureEncounter.second_arena(state, hero, 12523, 1) != "Blue.002":
		push_error("Ordinary mountain terrain must still roll Blue.002")
		failures += 1
	# A different scenario can explicitly ask for the mountain arena.
	state.script_name = "Maps/Custom/Other"
	var mountain := ELAdventureEncounter.new()
	if not mountain.prepare(state, hero, 12523) or mountain.battle.setup.arena != "Blue.002":
		push_error("Other scripts must retain Blue.002")
		failures += 1
	print("KINET CITY: 11 checks, %d failures" % failures)
	quit(1 if failures else 0)
