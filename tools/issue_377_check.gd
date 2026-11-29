extends SceneTree
## Player report #377 (second game; the battle clicks are shared by both).
##
## With a creature selected (its enchantments on the upper strip), a click on
## the enemy hero in the own attack phase did not move the focus to that hero;
## a click on the own hero did. The remake took any click on the enemy hero
## with a creature selected as the order to send that creature in, and when
## the creature could not go (an enemy creature, one already attacking) it
## showed the refusal and kept the selection, or recalled the attacker.
## The original sends the selected creature in only when it is an own
## creature, not yet attacking, that may attack now; any other click on a
## character selects it. The check drives real left clicks on the figures
## (windowed; headless it calls the click handler with the same character):
## - an enemy creature, then the enemy hero: the hero is selected and the
##   strip lists its enchantments, nothing attacks;
## - then the own hero, and back to the enemy creature: both selected;
## - an own ready creature, then the enemy hero: the creature attacks and
##   stays selected (the attack order is unchanged);
## - that attacking creature, then the enemy hero: the hero is selected and
##   the creature keeps attacking.
## The defence phase follows the same rule: a click on an attacker orders a
## block only when the selected own creature can block it; otherwise the
## attacker is selected, with no refusal shown (the original shows none):
## - an own ground creature, then an attacking flier: the flier is selected,
##   no block, no hint;
## - an enemy creature, then the flier: the flier is selected;
## - an own creature, then the ground attacker: the block is ordered.
## Through that block the ground rings follow the original, which draws one
## for the selected character and one for the character at the pointer: with
## the pointer on the attacker before and after the click, the own creature
## keeps the selection ring and the attacker has the hover ring; with the
## pointer moved away only the selection ring is left. (The remake used to
## draw a single ring, on the hovered figure instead of the selected one.)
## Set ISSUE_377_OUT to a folder to save captures (run windowed for them).
##
##   godot --headless --path game --script ../tools/issue_377_check.gd
##   godot --path game --script ../tools/issue_377_check.gd
##
## Needs the original games' files (user://profiles.json). Nothing is saved.

var fails := 0
var out := OS.get_environment("ISSUE_377_OUT")
var windowed := DisplayServer.get_name() != "headless"

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary:
		print("SKIP: no original game files configured (user://profiles.json)")
		quit(0)
		return
	for edition: String in ["el2", "el1"]:
		if not paths.has(edition):
			print("SKIP: no %s files configured" % edition)
			continue
		await _edition(edition)
	print("ISSUE 377: %d failure(s)" % fails)
	quit(fails)

func _idle(view: Node) -> void:
	for i in 900:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() \
				and view._effect_cast.is_empty() and not view._shown_held() and not view.figures_turning(): return

func _shot(edition: String, name: String) -> void:
	for i in 6: await process_frame
	if out.is_empty() or not windowed: return
	root.get_texture().get_image().save_png(out + "/issue377-%s-%s.png" % [edition, name])

## A ready creature of `side` with fixed strength and no abilities.
func _creature(view: Node, side: int, flags: Array = []) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 40)
	duel.cast_free(side, "GROG", [], false)
	await _idle(view)
	for id: int in duel.creatures:
		if before.has(id): continue
		var c: Dictionary = duel.creatures[id]
		c.base = [3, 9]
		c.flags = flags.duplicate()
		c.sick = false
		c.resting = false
		duel._refresh_stats(c)
		await _idle(view)
		return id
	return -1

## A screen point that picks character `id`: the figure's middle, searched
## upward from its feet.
func _point_of(view: Node, id: int) -> Vector2:
	var model: Node3D = view.models.get(id)
	if model == null: return Vector2(-1, -1)
	for step in 40:
		var at: Vector2 = view.camera.unproject_position(model.global_position + Vector3.UP * (0.2 + step * 0.15))
		if view._character_at(at) == id: return at
	return Vector2(-1, -1)

## A left click on character `id`: a real one through the window, or the
## click handler with the same character when headless.
func _click(view: Node, id: int) -> bool:
	var at := _point_of(view, id)
	if at.x < 0:
		print("  (no screen point picks character %d)" % id)
		return false
	if windowed:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		root.push_input(motion)
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = at
			event.global_position = at
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			root.push_input(event)
			await process_frame
	else:
		view._target(id)
	await process_frame
	await process_frame
	return true

## The enchantment ids the upper strip lists.
func _strip_ids(view: Node) -> Array:
	var ids := []
	for item: Dictionary in view.rail.strip.items:
		if item.get("meta", {}).has("enchantment"): ids.append(int(item.meta.enchantment))
	return ids

func _ids(duel: ELDuel, holder: int) -> Array:
	return duel.entity(holder).enchantments.map(func(e: Dictionary) -> int: return int(e.id))

func _edition(edition: String) -> void:
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	current_scene = view
	await process_frame
	if not view.profiles.has(edition):
		print("SKIP: %s files could not be mounted" % edition)
		view.queue_free()
		await process_frame
		return
	root.size = Vector2i(1440, 900)
	view._start(edition)
	await _idle(view)
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	for side in 2:
		duel.heroes[side].health = 30
		duel.heroes[side].spec = "NONE"
	view.demo = false
	await process_frame
	view._layout_hud()
	for i in 900:
		if view._human_turn() and duel.phase == ELDuel.Phase.ATTACK: break
		view.ai_clock = -1000.0
		await process_frame
	if not view._human_turn() or duel.phase != ELDuel.Phase.ATTACK:
		check(false, "%s: the player gets an attack phase" % edition)
		await _close(view)
		return
	var own := duel.attacker
	var enemy := 1 - own
	for id: int in duel.creatures.keys():
		duel.creatures.erase(id)
		view._remove_model(id)
	var mine := await _creature(view, own)
	var theirs := await _creature(view, enemy)
	if mine < 2 or theirs < 2:
		check(false, "%s: both creatures are summoned (%s)" % [edition, duel.error])
		await _close(view)
		return
	# Something to read on the strip: two enchantments on the enemy hero, one
	# on the enemy creature, none on the own hero.
	duel._mark(enemy, "DNFR", 0, 0)
	duel._mark(enemy, "DNFR", 0, 0)
	duel._mark(theirs, "DNFR", 0, 0)
	await _idle(view)
	view.selected_creature = -1
	view._refresh()
	await _idle(view)
	var label := "%s attack phase" % edition

	# The report: an enemy creature, then the enemy hero.
	check(await _click(view, theirs) and view.selected_creature == theirs, "%s: a click selects the enemy creature" % label)
	check(_strip_ids(view) == _ids(duel, theirs), "%s: the strip shows the creature's enchantment (%s)" % [label, _strip_ids(view)])
	await _shot(edition, "1-enemy-creature")
	check(await _click(view, enemy) and view.selected_creature == enemy, "%s: then a click on the enemy hero selects that hero (%d)" % [label, view.selected_creature])
	check(_strip_ids(view) == _ids(duel, enemy) and _strip_ids(view).size() == 2, "%s: the strip shows the enemy hero's enchantments (%s)" % [label, _strip_ids(view)])
	check(duel.attacks.is_empty(), "%s: nothing is sent into attack" % label)
	await _shot(edition, "2-enemy-hero")
	check(await _click(view, own) and view.selected_creature == own and _strip_ids(view).is_empty(), "%s: the own hero is selected too" % label)
	check(await _click(view, theirs) and await _click(view, enemy) and view.selected_creature == enemy, "%s: enemy creature, then enemy hero again" % label)

	# The attack order: an own ready creature, then the enemy hero.
	check(await _click(view, mine) and view.selected_creature == mine, "%s: a click selects the own creature" % label)
	check(await _click(view, enemy) and duel.attacks.has(mine) and view.selected_creature == mine, "%s: then a click on the enemy hero sends it into attack, still selected" % label)
	await _idle(view)
	await _shot(edition, "3-attacking")
	# An attacking creature selected: the enemy hero takes the focus, the
	# creature keeps attacking.
	check(await _click(view, mine) and view.selected_creature == mine, "%s: the attacking creature is selected" % label)
	check(await _click(view, enemy) and view.selected_creature == enemy and duel.attacks.has(mine), "%s: a click on the enemy hero selects it and the creature keeps attacking" % label)
	check(_strip_ids(view) == _ids(duel, enemy), "%s: the strip shows the enemy hero's enchantments again" % label)
	await _shot(edition, "4-enemy-hero-after-attack")
	await _defence(view, edition, mine, theirs)
	await _close(view)

## The enemy's attack: a ground creature and a flier come in. The computer
## is held (ai_clock), so the check plays the enemy's orders itself.
func _defence(view: Node, edition: String, mine: int, theirs: int) -> void:
	var label := "%s defence phase" % edition
	var duel: ELDuel = view.duel
	var own := duel.attacker
	var enemy := 1 - own
	duel.toggle_attack(mine)
	await _idle(view)
	for i in 8:
		if duel.attacker == enemy and duel.phase == ELDuel.Phase.ATTACK: break
		duel.end_phase()
		await _idle(view)
	if duel.attacker != enemy or duel.phase != ELDuel.Phase.ATTACK:
		check(false, "%s: the enemy gets its attack phase" % label)
		return
	var flier := await _creature(view, enemy, ["Fly"])
	for id: int in [mine, theirs]:
		duel.creatures[id].sick = false
		duel.creatures[id].resting = false
	var ok := flier >= 2 and duel.toggle_attack(theirs) and duel.toggle_attack(flier) and duel.end_phase()
	await _idle(view)
	check(ok and duel.phase == ELDuel.Phase.DEFENCE and view._human_turn(), "%s: the enemy attacks with a ground creature and a flier (%s)" % [label, duel.error])
	if duel.phase != ELDuel.Phase.DEFENCE or not view._human_turn(): return
	# An own ground creature cannot block the flier: the click selects it.
	check(await _click(view, mine) and view.selected_creature == mine, "%s: a click selects the own ground creature" % label)
	var hint_at: int = view._hint_ms
	check(await _click(view, flier) and view.selected_creature == flier, "%s: then a click on the flier selects the flier (%d)" % [label, view.selected_creature])
	check(duel.blocks.is_empty(), "%s: no block is ordered" % label)
	check(view._hint_ms == hint_at, "%s: no refusal is shown (%s)" % [label, view.notice.text if view._hint_ms != hint_at else ""])
	await _shot(edition, "5-flier")
	# An enemy creature selected, then an attacker: that attacker is selected.
	check(await _click(view, theirs) and await _click(view, flier) and view.selected_creature == flier and duel.blocks.is_empty(), "%s: enemy creature, then the flier: the flier is selected" % label)
	# A valid block still works.
	check(await _click(view, mine), "%s: own creature selected" % label)
	# The pointer on the attacker before the click: the selected creature
	# keeps its ring, the attacker gets the hover ring (both, as the original).
	await _hover(view, theirs)
	await _shot(edition, "6a-before-block")
	_rings(view, label + " before the click", mine, theirs)
	check(await _click(view, theirs), "%s: then a click on the ground attacker" % label)
	check(int(duel.blocks.get(mine, -1)) == theirs and view.selected_creature == mine, "%s: the block is ordered and the creature stays selected" % label)
	await _shot(edition, "6b-block")
	_rings(view, label + " right after the click", mine, theirs)
	await _idle(view)
	# The pointer moved away from every figure: only the selection ring is left.
	await _hover(view, -1)
	await _shot(edition, "6c-pointer-away")
	_rings(view, label + " with the pointer away", mine, -1)

## Moves the pointer onto character `id`, or to open ground for -1.
func _hover(view: Node, id: int) -> void:
	var at := _point_of(view, id) if id >= 0 else Vector2(720, 700)
	if windowed:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		root.push_input(motion)
	else:
		view.combat_hover = id
	for i in 10: await process_frame

## The selection ring sits under `selected`, the hover ring under `hovered`
## (none for -1). A walking figure is up to a frame ahead of its ring.
func _rings(view: Node, label: String, selected: int, hovered: int) -> void:
	var ring: ELSelectionRing = view.selection_ring
	if ring == null or ring.textures.is_empty():
		check(false, "%s: the battle has ground rings" % label)
		return
	var near := func(node: MeshInstance3D, id: int) -> bool:
		return node.visible and Vector2(node.global_position.x, node.global_position.z).distance_to(Vector2(view.models[id].global_position.x, view.models[id].global_position.z)) < 0.25
	check(ring.selected_uid == selected and near.call(ring._selected, selected), "%s: the selection ring is under the selected character %d (%d)" % [label, selected, ring.selected_uid])
	if hovered >= 0:
		check(ring.hover_uid == hovered and near.call(ring._hover, hovered), "%s: the hover ring is under character %d (%d)" % [label, hovered, ring.hover_uid])
	else:
		check(ring.hover_uid == -1 and not ring._hover.visible, "%s: no hover ring (%d)" % [label, ring.hover_uid])

func _close(view: Node) -> void:
	view.queue_free()
	await process_frame
	await process_frame
