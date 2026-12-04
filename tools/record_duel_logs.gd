extends SceneTree
## Records Etherlords II duels as reference logs for a reimplementation of
## the duel rules (the standalone Discord duel app). Each duel is one JSON
## Lines file: a start line with the seed, the start options and the state,
## then one line per command tried, with whether the rules took it and the
## state after it. Commands come from ELCombatSearch.legal (always taken)
## mixed with random tries the rules may refuse, so refusals are checked too.
##
##   godot --headless --path game --script ../tools/record_duel_logs.gd -- \
##       --out=<folder> [--duels=N] [--seed=N] [--shard=I/N] [--el2=<folder>]
##       [--force=CARD,...]
##
## Command shapes (as ELCombatSearch.apply, plus artifacts):
##   {"kind":"end_phase"}
##   {"kind":"cast","index":i,"target":t,"grave":g,"power":p}
##   {"kind":"ability","id":id,"key":k,"target":t,"choice":c,"amount":a}
##   {"kind":"attack","id":id}                     (toggles the attack)
##   {"kind":"block","id":blocker,"target":attacker}
##   {"kind":"artifact","side":s,"index":i,"target":t,"choice":c}
## Needs the player's Etherlords II files (user://profiles.json or --el2=).

const ROUND_CAP := 40
const STEP_CAP := 3000
const FACTIONS := ["Red", "Green", "Black", "Blue"]

var profile: ELProfile
var random := RandomNumberGenerator.new()
var presets: Array[Dictionary] = []

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.substr(name.length() + 3)
	return fallback

func _initialize() -> void:
	var folder := _arg("el2", "")
	if folder.is_empty() and FileAccess.file_exists("user://profiles.json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
		if saved is Dictionary: folder = String(saved.get("el2", ""))
	profile = ELProfile.new()
	if folder.is_empty() or not profile.mount("el2", folder):
		printerr("Etherlords II files are required: pass --el2=<folder>")
		quit(1)
		return
	var out := _arg("out", "")
	if out.is_empty():
		printerr("Pass --out=<folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	presets = ELDuelPresets.shipped(profile)
	var duels := int(_arg("duels", "20"))
	var seed_base := int(_arg("seed", "1"))
	var shard := _arg("shard", "0/1")
	var written := 0
	for index in duels:
		if index % int(shard.get_slice("/", 1)) != int(shard.get_slice("/", 0)): continue
		random.seed = hash([seed_base, index])
		var options := _options()
		if options.is_empty(): continue
		var seed_value := int(random.randi() & 0x7fffffff)
		var path := out.path_join("duel_%05d.jsonl" % index)
		if _record(path, seed_value, options): written += 1
	print("Recorded %d duels in %s" % [written, out])
	quit(0)

## Start options: a shipped preset or a random book for each side.
func _options() -> Dictionary:
	for attempt in 50:
		var players: Array = []
		for side in 2: players.append(_player())
		var trial := ELDuel.new()
		var options := {"players": players}
		if trial.start(profile, 1, options): return options
	return {}

func _player() -> Dictionary:
	# --faction=<name> with --force plays only built books of that faction, so
	# every duel holds the forced cards.
	var only := _arg("faction", "")
	if only.is_empty() and random.randf() < 0.5 and not presets.is_empty():
		return ELDuelPresets.choice(profile, presets[random.randi() % presets.size()])
	var faction: String = only if not only.is_empty() else FACTIONS[random.randi() % FACTIONS.size()]
	var pool := ELCatalog.available_cards(profile, faction)
	var cards: Array = []
	for card: String in _arg("force", "").split(",", false):
		if card in pool: cards.append(card)
	while cards.size() < 16 and not pool.is_empty():
		var card: String = pool[random.randi() % pool.size()]
		if cards.count(card) < 4: cards.append(card)
	var level := 1 + random.randi() % 13
	return {"faction": faction, "level": level, "cards": cards, "skills": {"PRVD": 0}}

func _record(path: String, seed_value: int, options: Dictionary) -> bool:
	var duel := ELDuel.new()
	if not duel.start(profile, seed_value, options):
		printerr("Cannot start: " + duel.error)
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_line(JSON.stringify({"type": "start", "seed": seed_value, "options": options, "state": duel.snapshot()}, "", false, true))
	var steps := 0
	while duel.phase != ELDuel.Phase.FINISHED and duel.round_number <= ROUND_CAP and steps < STEP_CAP:
		steps += 1
		var command := {}
		if random.randf() < 0.55:
			var legal := ELCombatSearch.legal(duel)
			# End the phase less often than the other moves, so armies grow.
			if legal.size() > 1 and random.randf() < 0.8: legal.pop_back()
			command = _full(legal[random.randi() % legal.size()])
		else:
			command = _random_command(duel)
		var ok := _apply(duel, command)
		file.store_line(JSON.stringify({"type": "step", "cmd": command, "ok": ok, "state": duel.snapshot() if ok else null}, "", false, true))
	file.store_line(JSON.stringify({"type": "end", "winner": duel.winner, "round": duel.round_number, "steps": steps}, "", false, true))
	file.close()
	return true

## Every field of a command, so a log reads the same in any language.
func _full(command: Dictionary) -> Dictionary:
	match String(command.kind):
		"cast": return {"kind": "cast", "index": int(command.index), "target": int(command.get("target", -1)), "grave": int(command.get("grave", -1)), "power": int(command.get("power", 0))}
		"ability": return {"kind": "ability", "id": int(command.id), "key": String(command.key), "target": int(command.get("target", -1)), "choice": int(command.get("choice", -1)), "amount": int(command.get("amount", -1))}
		"attack": return {"kind": "attack", "id": int(command.id)}
		"block": return {"kind": "block", "id": int(command.id), "target": int(command.target)}
	return {"kind": String(command.kind)}

func _apply(duel: ELDuel, c: Dictionary) -> bool:
	match String(c.kind):
		"artifact": return duel.use_artifact(int(c.side), int(c.index), int(c.target), int(c.choice))
	return ELCombatSearch.apply(duel, c)

## A command the rules may well refuse: any hand slot, ability, target and
## choice from what is on the table.
func _random_command(duel: ELDuel) -> Dictionary:
	var side := duel.active_side()
	var ids: Array = [0, 1]
	ids.append_array(duel.creatures.keys())
	var targets: Array = [-1]
	targets.append_array(ids)
	var enchantments: Array = [-1]
	for id: int in ids:
		for e: Dictionary in duel.entity(id).get("enchantments", []): enchantments.append(int(e.id))
	var roll := random.randi() % 100
	if roll < 40:
		var hand: Array = duel.heroes[side].hand
		return {"kind": "cast", "index": random.randi() % (hand.size() + 1), "target": _pick(targets),
			"grave": _pick([-1, -1, 0, 1, 2]), "power": random.randi() % (int(duel.heroes[side].mana) + 2)}
	if roll < 65:
		var id: int = _pick(ids)
		var keys: Array = ["bogus"]
		for ability: Dictionary in duel.abilities(id): keys.append(String(ability.key))
		return {"kind": "ability", "id": id, "key": _pick(keys), "target": _pick(targets),
			"choice": _pick(enchantments if random.randf() < 0.7 else [-1, 0, 1, 1000]), "amount": _pick([-1, 0, 1, 2, 3])}
	if roll < 80:
		return {"kind": "attack", "id": _pick(ids)}
	if roll < 95:
		var attackers: Array = duel.attacks.duplicate()
		attackers.append_array(ids)
		return {"kind": "block", "id": _pick(ids), "target": _pick(attackers)}
	return {"kind": "artifact", "side": side, "index": random.randi() % 3, "target": _pick(targets), "choice": _pick([-1, 0, 1])}

func _pick(values: Array) -> Variant:
	return values[random.randi() % values.size()]
