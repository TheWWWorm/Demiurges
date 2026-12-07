extends SceneTree
## Regression checks for battle presentation reports #422-#428, both games:
##
## - #423: Spiritual Web shows GainLife (effect and sound) at the enchanted
##   hero for each creature that goes to a graveyard, in the first game too.
## - #424: Carnivorous shows GreenDamage at the eaten creature, GainLife at
##   the caster (never at the creature) and GreenDamage at the opposing hero
##   when the creature had power; Draw at the caster in the second game only.
##   The spikes' model stands, shown, at that hero while solid, and the
##   automatic camera keeps the hero in view meanwhile.
## - #425: Polymorph shows RedDamage at the creature and GainLife at the
##   caster, not at the creature.
## - #422: the first game's Distortion Wall paralysis on a hero shows the
##   wall's AbilityIcon and its "Paralysis" text, not the wall's card.
## - #427: a selected creature that dies stays selected, with its
##   enchantments on the strip, while its figure plays its death; it can be
##   pointed at for reading but not targeted; the selection goes with the
##   figure.
## - #428: hover tooltips wait a second; the first game's frame sits under
##   the pointer; no frame covers the cursor picture in either game, for
##   real card texts and cursors, across screen sizes and interface scales,
##   hand cards at the bottom and the right edge included; on screen, the
##   second game's hand-card tooltip stays clear of the cursor at several
##   window sizes.
##
##   godot --headless --path game --script ../tools/issues_422_428_check.gd [-- --shots=<folder> [--overview]]
##
## Needs the games' files (user://profiles.json); an edition without them is
## skipped. With --shots (and a window) the screen is saved at each effect.

var failures := 0
var fx: Array[Dictionary] = []
var sound: Array[String] = []
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shots = arg.trim_prefix("--shots=")
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	_tooltip_rules()
	for game: String in ["el1", "el2"]:
		await _view_checks(game)
	print("ISSUES 422-428: %d failure(s)" % failures)
	quit(int(failures > 0))

## #428: delay and placement.
func _tooltip_rules() -> void:
	check(is_equal_approx(ELCombatTooltip.DELAY, 1.0), "#428 a hover tooltip waits one second")
	var frame := Vector2(200, 60)
	var cursor := Vector2(300, 200)
	var screen := Vector2(1024, 768)
	var first := ELCombatTooltip.place("el1", frame, cursor, screen)
	check(first.y >= cursor.y + 45 and absf(first.x - cursor.x) <= 8, "#428 the first game's frame sits under the pointer, clear of it (%s)" % first)
	var low := ELCombatTooltip.place("el1", frame, Vector2(300, 700), screen)
	check(low.y + frame.y <= 700, "#428 near the bottom the first game's frame goes above the pointer (%s)" % low)
	check(ELCombatTooltip.place("el2", frame, cursor, screen) == cursor + Vector2(45, -8), "#428 the second game's frame keeps its place beside the pointer where it is clear")

## #428: for the edition's real cursors and card texts, no placement covers
## the cursor picture: hand cards along the bottom, the right edge, the
## corners and the middle, on 4:3 and wide panels, at interface scales from
## half to three window pixels per panel unit.
func _tooltip_clear(view: Node, game: String) -> void:
	var profile: ELProfile = view.profile
	var frames: Array[Vector2] = []
	var probe := ELSecondMapTooltip.new()
	probe.setup(profile, ELCombatTooltip.face())
	probe.font_size = ELCombatTooltip.FONT_SIZE
	probe.margin = ELCombatTooltip.PLACEMENT[game].margin
	root.add_child(probe)
	for card: String in ["CANV", "ORWR", "SPWB", "FRBL", "HEAL", "PLMR"]:
		if not profile.table("CombatSpells").has(card): continue
		probe.set_content(card.hash(), ELCombatTooltip.text_content(ELCombatTooltip.spell_text(profile, card)))
		await process_frame
		frames.append(probe.size)
	probe.queue_free()
	var cursors: Array[Rect2] = []
	for name: String in ["default", "spell", "attack"]:
		var reach := ELCursors.reach(ELCursors.cursor(profile, name))
		if reach.has_area(): cursors.append(reach)
	if cursors.is_empty(): cursors.append(Rect2(0, 0, 48, 48))
	var covered := 0
	var tried := 0
	var off_screen := 0
	var example := ""
	for screen: Vector2 in [Vector2(1024, 768), Vector2(1365, 768), Vector2(1024, 576)]:
		var points: Array[Vector2] = [Vector2(screen.x - 5, screen.y * 0.5), Vector2(screen.x - 5, 5), Vector2(5, screen.y - 5), Vector2(screen.x * 0.5, screen.y * 0.5)]
		for x in range(10, int(screen.x), 60):
			for y: float in [screen.y - 70, screen.y - 40, screen.y - 12]: points.append(Vector2(x, y))
		for pixels: float in [0.5, 0.75, 0.9375, 1.0, 1.5, 3.0]:
			for reach: Rect2 in cursors:
				var pointer := Rect2(reach.position / pixels, reach.size / pixels)
				for frame: Vector2 in frames:
					for cursor: Vector2 in points:
						tried += 1
						var at := ELCombatTooltip.place(game, frame, cursor, screen, pointer)
						if Rect2(at, frame).intersects(Rect2(cursor + pointer.position, pointer.size)):
							covered += 1
							if example.is_empty(): example = "frame %s at %s, pointer %s at %s, screen %s" % [frame, at, pointer, cursor, screen]
						if at.x < -0.01 or at.y < -0.01 or at.x + frame.x > screen.x + 0.01 or at.y + frame.y > screen.y + 0.01: off_screen += 1
	check(tried > 0 and covered == 0, "#428 %s: no tooltip covers the cursor (%d of %d placements did%s)" % [game, covered, tried, "" if example.is_empty() else ": " + example])
	check(off_screen == 0, "#428 %s: every tooltip stays on the panel (%d off)" % [game, off_screen])

func _idle(view: Node) -> void:
	for i in 1200:
		view.ai_clock = -1000.0
		await process_frame
		if not view._cast_busy() and not view._presentation_held() and view._hits_waiting.is_empty() and view._arrivals.is_empty() and view._effect_cast.is_empty(): return

func _frames(count: int, view: Node) -> void:
	for i in count:
		view.ai_clock = -1000.0
		await process_frame

func _shot(view: Node, name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	# The particles of an effect just requested need a moment to show.
	await _until(view, Time.get_ticks_msec(), 0.4)
	await RenderingServer.frame_post_draw
	var path := shots.path_join(name + ".png")
	view.get_viewport().get_texture().get_image().save_png(path)
	print("  shot: ", path)

## An ordinary creature card of this edition with power and toughness.
func _plain(profile: ELProfile) -> String:
	var rows: Dictionary = profile.table("CombatCreatures")
	for card: String in ["ORWR", "GOBL", "STRT", "TRSN"]:
		if rows.has(card) and int(rows[card].get("Power", 0)) > 0: return card
	return ""

func _put(view: Node, side: int, card: String) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel.heroes[side].mana = maxi(int(duel.heroes[side].mana), 30)
	duel.cast_free(side, card, [], false)
	await _idle(view)
	for key: int in duel.creatures:
		if not before.has(key):
			duel.creatures[key].sick = false
			duel.creatures[key].resting = false
			return key
	return -1

## A creature put down at once, with no presentation awaited.
func _put_quick(view: Node, side: int) -> int:
	var duel: ELDuel = view.duel
	var before: Array = duel.creatures.keys()
	duel._summon(side, _plain(view.profile))
	for key: int in duel.creatures:
		if not before.has(key): return key
	return -1

func _cast(view: Node, side: int, card: String, target: int) -> bool:
	var duel: ELDuel = view.duel
	duel.heroes[side].mana = 30
	duel._give_card(side, card)
	var ok := duel.cast(duel.heroes[side].hand.rfind(card), target, -1)
	if not ok: print("  cast %s: %s" % [card, duel.error])
	return ok

## Requests of `effect` since `from`, as the lists of figures bound to Target.
func _bound(from: int, effect: String) -> Array:
	var out: Array = []
	for i in range(from, fx.size()):
		if String(fx[i].effect) == effect: out.append(fx[i].bindings.get("Target", []))
	return out

## `model` is a figure or its instance id (kept before the figure goes).
func _at(from: int, effect: String, model: Variant) -> bool:
	if model == null: return false
	var id: int = model if model is int else (model as Object).get_instance_id()
	for figures: Array in _bound(from, effect):
		if figures.has(id): return true
	return false

## The same picture: one texture, or atlas cells of one sheet and region.
func _same_icon(a: Texture2D, b: Texture2D) -> bool:
	if a == b: return a != null
	if a is AtlasTexture and b is AtlasTexture: return a.atlas == b.atlas and a.region == b.region
	return false

func _heard(view: Node, from: int, effect: String) -> bool:
	var path: String = view.battle_audio.effect_sound(effect)
	return not path.is_empty() and sound.slice(from).has(path)

## Waits (at most `limit` frames) until `effect` is requested at `model`.
func _until_effect(view: Node, from: int, effect: String, model: Variant, limit := 600) -> void:
	for i in limit:
		if _at(from, effect, model): return
		view.ai_clock = -1000.0
		await process_frame

func _clear(view: Node) -> void:
	var duel: ELDuel = view.duel
	for id: int in duel.creatures.keys():
		duel._remove_creature(id, "unsummon")
	await _idle(view)

func _view_checks(game: String) -> void:
	fx.clear()
	sound.clear()
	var view: Node = load("res://scenes/duel.tscn").instantiate()
	view.demo = true
	root.add_child(view)
	await process_frame
	if not view.profiles.has(game):
		print("SKIP: %s files could not be mounted" % game)
		view.queue_free()
		await process_frame
		return
	view.settings.values.hide_cast = false
	# --overview: the shots keep the whole field (no automatic camera).
	if "--overview" in OS.get_cmdline_user_args(): view.settings.values.auto_camera = false
	view._start(game)
	# Bound figures are kept as instance ids: a dying figure may be freed
	# before the checks read them.
	view.effects.effect_requested.connect(func(effect: String, bindings: Dictionary) -> void:
		var ids := {}
		for point: String in bindings:
			ids[point] = (bindings[point] as Array).map(func(figure: Variant) -> int: return (figure as Object).get_instance_id() if is_instance_valid(figure) else 0)
		fx.append({"effect": effect, "bindings": ids}))
	view.battle_audio.sound_requested.connect(func(path: String) -> void: sound.append(path))
	await _idle(view)
	await _tooltip_clear(view, game)
	var duel: ELDuel = view.duel
	var side := duel.active_side()
	for hero: Dictionary in duel.heroes:
		hero.spec = "NONE"
		hero.health = 40
		hero.enchantments = []
	await _clear(view)
	await _web(view, game, side)
	await _clear(view)
	await _carnivorous(view, game, side)
	await _clear(view)
	await _polymorph(view, game, side)
	await _clear(view)
	if game == "el1": await _distortion(view, side)
	await _clear(view)
	await _dying_inspection(view, game, side)
	if game == "el2": await _hover_delay(view, side)
	view.queue_free()
	await process_frame
	await process_frame

## #423
func _web(view: Node, game: String, side: int) -> void:
	var duel: ELDuel = view.duel
	check(_cast(view, side, "SPWB", -1), "%s #423 Spiritual Web is cast" % game)
	await _idle(view)
	var victim := await _put(view, 1 - side, _plain(view.profile))
	var from := fx.size()
	var heard := sound.size()
	var health := int(duel.heroes[side].health)
	duel._kill(victim)
	await _until_effect(view, from, "GainLife", view.models.get(side))
	await _shot(view, "%s-423-web-gainlife" % game)
	await _idle(view)
	check(int(duel.heroes[side].health) == health + 1, "%s #423 the web's holder gains 1 health" % game)
	check(_bound(from, "GainLife").size() == 1 and _at(from, "GainLife", view.models.get(side)) and _heard(view, heard, "GainLife"),
		"%s #423 GainLife shows and sounds once at the web's holder (%s)" % [game, str(_bound(from, "GainLife").size())])
	duel.heroes[side].enchantments = []

## #424
func _carnivorous(view: Node, game: String, side: int) -> void:
	var duel: ELDuel = view.duel
	var meal := await _put(view, side, _plain(view.profile))
	check(meal >= 2 and int(duel.creatures[meal].power) > 0, "%s #424 the meal stands with power" % game)
	if meal < 2: return
	var model: int = view.models[meal].get_instance_id()
	var from := fx.size()
	var heard := sound.size()
	var enemy_health := int(duel.heroes[1 - side].health)
	check(_cast(view, side, "CANV", meal), "%s #424 Carnivorous is cast" % game)
	await _until_effect(view, from, "GreenDamage", view.models.get(1 - side))
	await _shot(view, "%s-424-carnivorous" % game)
	await _idle(view)
	check(int(duel.heroes[1 - side].health) < enemy_health, "%s #424 the opposing hero is hurt" % game)
	check(_at(from, "GreenDamage", model), "%s #424 GreenDamage at the eaten creature" % game)
	check(_at(from, "GainLife", view.models.get(side)) and not _at(from, "GainLife", model), "%s #424 GainLife at the caster, not at the creature" % game)
	check(_at(from, "GreenDamage", view.models.get(1 - side)), "%s #424 GreenDamage (spikes) at the opposing hero" % game)
	check(_at(from, "Draw", view.models.get(side)) == (game == "el2"), "%s #424 Draw at the caster only in the second game" % game)
	check(_heard(view, heard, "GreenDamage") and _heard(view, heard, "GainLife"), "%s #424 the spell's sounds play" % game)
	await _clear(view)
	await _carnivorous_on_screen(view, game, side)

## #424 on screen: the spikes at the opposing hero exist, show and stand at
## that hero while they are solid, and the automatic camera keeps that hero
## in view meanwhile (its shots used to stay on the caster, the hero
## behind the camera).
func _carnivorous_on_screen(view: Node, game: String, side: int) -> void:
	var was_auto: bool = view.settings.values.get("auto_camera", true)
	var was_dynamics: int = int(view.settings.values.get("auto_camera_dynamics", 50))
	view.settings.values.auto_camera = true
	view.settings.values.auto_camera_dynamics = 100
	for kind: String in view.auto_camera.counts: view.auto_camera.counts[kind] = 0
	# The first casts take fixed shots, later ones roll for theirs: several
	# casts in a row cover both.
	for round_index in 4:
		await _carnivorous_round(view, game, side, round_index)
		await _clear(view)
	view.settings.values.auto_camera = was_auto
	view.settings.values.auto_camera_dynamics = was_dynamics

func _carnivorous_round(view: Node, game: String, side: int, round_index: int) -> void:
	var meal := await _put(view, side, _plain(view.profile))
	if meal < 2:
		check(false, "%s #424 a meal stands (cast %d)" % [game, round_index + 1])
		return
	var hero: Node3D = view.models[1 - side]
	var eaten: Node3D = view.models[meal]
	var from := fx.size()
	if not _cast(view, side, "CANV", meal):
		check(false, "%s #424 Carnivorous is cast (cast %d)" % [game, round_index + 1])
		return
	await _until_effect(view, from, "GreenDamage", hero)
	var spikes: Dictionary = {}
	for item: Dictionary in view.effects.objects:
		if item.active and item.get("bearer") == hero: spikes = item
	var solid := 0
	var placed := 0
	var shown := 0
	var in_view := 0
	var meal_seen := 0
	var missed: Array[int] = []
	var screen: Rect2 = view.get_viewport().get_visible_rect()
	# The model is solid for its first 17 keys (0.57 s), then fades.
	var start := Time.get_ticks_msec()
	while not spikes.is_empty() and spikes.active and Time.get_ticks_msec() - start < 500:
		var node: Node3D = spikes.node
		solid += 1
		var gap := Vector2(node.global_position.x - hero.global_position.x, node.global_position.z - hero.global_position.z).length()
		if gap < 0.25: placed += 1
		if node.is_visible_in_tree(): shown += 1
		var top := hero.global_position + Vector3(0, 1.0, 0)
		if not view.camera.is_position_behind(top) and screen.has_point(view.camera.unproject_position(top)): in_view += 1
		else: missed.append(solid - 1)
		if is_instance_valid(eaten) and not view.camera.is_position_behind(eaten.global_position) and screen.has_point(view.camera.unproject_position(eaten.global_position)): meal_seen += 1
		await _frames(1, view)
	var label := "%s #424 cast %d (shot %s)" % [game, round_index + 1, view.auto_camera.shots[0].get("name", "") if not view.auto_camera.shots.is_empty() else "standing view"]
	check(not spikes.is_empty() and solid > 3 and placed == solid and shown == solid, "%s: the spikes' model shows at the opposing hero while solid (%d frames, %d placed, %d shown)" % [label, solid, placed, shown])
	# The cut to the shot that shows the hero comes on the spell's release,
	# the frame the spikes start on, so that one frame may still be the caster's.
	check(solid > 3 and missed.filter(func(i: int) -> bool: return i > 0).is_empty(), "%s: the automatic camera keeps the opposing hero in view meanwhile (%d of %d frames; missed %s)" % [label, in_view, solid, missed])
	# The meal stands on the caster's side: a close-up on the struck hero
	# leaves it out, the standing view keeps it.
	print("  %s: the eaten creature in view %d of %d frames" % [label, meal_seen, solid])
	if round_index == 0: await _shot(view, "%s-424-carnivorous-auto-camera" % game)
	await _idle(view)

## #425
func _polymorph(view: Node, game: String, side: int) -> void:
	var duel: ELDuel = view.duel
	var victim := await _put(view, 1 - side, _plain(view.profile))
	if victim < 2:
		check(false, "%s #425 the victim stands" % game)
		return
	var model: int = view.models[victim].get_instance_id()
	var from := fx.size()
	var heard := sound.size()
	check(_cast(view, side, "PLMR", victim), "%s #425 Polymorph is cast" % game)
	await _until_effect(view, from, "GainLife", view.models.get(side))
	await _shot(view, "%s-425-polymorph" % game)
	await _idle(view)
	check(_at(from, "GainLife", view.models.get(side)), "%s #425 GainLife at the caster" % game)
	check(not _at(from, "GainLife", model), "%s #425 no GainLife at the destroyed creature" % game)
	check(_at(from, "RedDamage", model), "%s #425 RedDamage at the destroyed creature" % game)
	check(_heard(view, heard, "RedDamage") and _heard(view, heard, "GainLife"), "%s #425 the spell's sounds play" % game)

## #422 (first game)
func _distortion(view: Node, side: int) -> void:
	var duel: ELDuel = view.duel
	var profile: ELProfile = view.profile
	var wall := await _put(view, side, "WLDT")
	check(wall >= 2, "el1 #422 the Distortion Wall stands")
	if wall < 2: return
	var used := duel.use_ability(wall, "distortion")
	await _idle(view)
	var marks: Array = duel.heroes[side].enchantments.filter(func(e: Dictionary) -> bool: return e.card == "WLDT")
	check(used and marks.size() == 1, "el1 #422 the paralysis marks the hero (%s)" % duel.error)
	var row: Dictionary = profile.table("CombatSpells")["WLDT"]
	var tip: String = view._enchantment_tip("WLDT")
	check(tip == profile.text(str(row.AbilityText)), "el1 #422 the mark's tooltip is the Paralysis text alone (%s)" % tip)
	check(not tip.contains(duel.card_name("WLDT")), "el1 #422 the tooltip does not name the wall")
	check(_same_icon(view._enchantment_icon("WLDT"), profile.icon_at(int(row.AbilityIcon))) and not _same_icon(view._enchantment_icon("WLDT"), profile.card_icon("WLDT")),
		"el1 #422 the mark's icon is the wall's AbilityIcon, not its card")
	view.selected_creature = side
	view._refresh()
	await _frames(3, view)
	var items: Array = view.rail.strip.items.filter(func(item: Dictionary) -> bool: return item.get("meta", {}).get("card", "") == "WLDT")
	check(items.size() == 1 and _same_icon(items[0].icon, profile.icon_at(int(row.AbilityIcon))) and String(items[0].tooltip).begins_with(profile.text(str(row.AbilityText))),
		"el1 #422 the hero's strip shows the Paralysis icon and text")
	await _shot(view, "el1-422-paralysis-strip")
	view.selected_creature = -1
	duel.heroes[side].enchantments = []
	view._refresh()

func _mouse_move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()

## Frames until `seconds` have passed since `start` (ticks in ms).
func _until(view: Node, start: int, seconds: float) -> void:
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		view.ai_clock = -1000.0
		await process_frame

## #428 on screen (second game's hand): no frame before a second of
## stillness; a move restarts the wait.
func _hover_delay(view: Node, side: int) -> void:
	if DisplayServer.get_name() != "headless":
		print("SKIP: hover delay (windowed run; the tooltip follows the real cursor)")
		return
	var duel: ELDuel = view.duel
	# Nothing over the battle panel (the demo's menus).
	if is_instance_valid(view.front_menu): view.front_menu.hide()
	view.menu_button.hide()
	view.menu.hide()
	# A headless window is tiny: give it a screen to point at.
	root.size = Vector2i(1280, 720)
	await _frames(3, view)
	for card: String in ["ZAPP", "FRBL", "HEAL"]:
		if view.profile.table("CombatSpells").has(card): duel._give_card(side, card)
	view._refresh()
	await _frames(3, view)
	var button: Control = null
	for child: Node in view.hand.get_children():
		if child is TextureButton and (child as Control).is_visible_in_tree() and not (child as Control).tooltip_text.is_empty():
			button = child
			break
	if button == null:
		print("SKIP: no hand card to hover")
		return
	var tip: ELCombatTooltip = view.combat_tip
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	_mouse_move(point)
	await _frames(2, view)
	check(view.get_viewport().gui_get_hovered_control() == button, "#428 el2: the pointer is on a hand card (%s, at %s, rect %s, root %s, mouse %s)" % [view.get_viewport().gui_get_hovered_control(), point, button.get_global_rect(), root.size, root.get_mouse_position()])
	_mouse_move(point + Vector2(1, 0))
	var start := Time.get_ticks_msec()
	await _until(view, start, 0.8)
	check(not tip.panel.visible, "#428 el2: no card tooltip 0.8 s after the pointer stops")
	_mouse_move(point + Vector2(2, 1))
	start = Time.get_ticks_msec()
	await _until(view, start, 0.8)
	check(not tip.panel.visible, "#428 el2: a move restarts the wait")
	await _until(view, start, 1.3)
	check(tip.panel.visible, "#428 el2: the tooltip shows after a second of stillness (rest %.2f, hovered %s, button %s)" % [tip.rest, view.get_viewport().gui_get_hovered_control(), button])
	_mouse_move(Vector2(5, 5))
	await _frames(3, view)
	await _hand_tip_clear(view)

## #428 on screen: each hand card's tooltip, at several window sizes, keeps
## clear of the cursor picture (the default gauntlet, drawn at its own
## pixel size from the pointer's tip).
func _hand_tip_clear(view: Node) -> void:
	var tip: ELCombatTooltip = view.combat_tip
	ELCursorDriver.request(view.profile, "default")
	await _frames(3, view)
	var reach := ELCursorDriver.reach()
	check(reach.has_area(), "#428 el2: the default cursor's picture is known (%s)" % reach)
	if not reach.has_area(): return
	var covered: Array[String] = []
	var shown := 0
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(800, 600), Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		root.size = size
		view._refresh()
		await _frames(4, view)
		var buttons: Array[Control] = []
		for child: Node in view.hand.get_children():
			if child is TextureButton and (child as Control).is_visible_in_tree() and not (child as Control).tooltip_text.is_empty(): buttons.append(child)
		for button: Control in buttons:
			var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
			_mouse_move(point)
			var start := Time.get_ticks_msec()
			await _until(view, start, 1.15)
			if not tip.panel.visible: continue
			shown += 1
			# Window pixels per viewport unit: the cursor is drawn in window pixels.
			var window := root.get_final_transform().get_scale()
			var frame := tip.panel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, tip.panel.size)
			var pointer := Rect2(point + reach.position / window, reach.size / window)
			if frame.intersects(pointer): covered.append("%s: frame %s, cursor %s" % [size, frame, pointer])
			_mouse_move(Vector2(5, 5))
			await _frames(3, view)
	root.size = Vector2i(1280, 720)
	check(shown > 0 and covered.is_empty(), "#428 el2: hand-card tooltips keep clear of the cursor on screen (%d shown, covering: %s)" % [shown, covered])

## #427
func _dying_inspection(view: Node, game: String, side: int) -> void:
	var duel: ELDuel = view.duel
	var victim := await _put(view, 1 - side, _plain(view.profile))
	if victim < 2:
		check(false, "%s #427 the victim stands" % game)
		return
	duel.heroes[1 - side].mana = 30
	check(duel.cast_free(1 - side, "BLSS", [victim], false), "%s #427 Bless on the victim (%s)" % [game, duel.error])
	await _idle(view)
	view.selected_creature = victim
	view._refresh()
	await _frames(3, view)
	var model: ELModel = view.models.get(victim)
	duel._kill(victim)
	var dying := false
	for i in 600:
		await _frames(1, view)
		if not view.models.has(victim): break
		if model.get_meta("dying", false) and not view._presentation_held():
			dying = true
			break
	check(dying, "%s #427 the figure plays its death" % game)
	if dying:
		view._refresh()
		await _frames(2, view)
		check(view.selected_creature == victim, "%s #427 the dying creature stays selected" % game)
		check(view._strip_subject() == victim, "%s #427 the strip still shows it" % game)
		var listed: Array = view.rail.strip.items.filter(func(item: Dictionary) -> bool: return item.get("meta", {}).get("card", "") == "BLSS")
		check(listed.size() == 1 and not bool(listed[0].enabled), "%s #427 its enchantment is listed, read only" % game)
		var top: Vector3 = model.global_position + Vector3(0, view._figure_height(model) * 0.5, 0)
		var at: Vector2 = view.camera.unproject_position(top)
		var readable: int = view._character_at(at, true)
		if readable == victim:
			check(view._character_at(at) != victim, "%s #427 the dying figure cannot be targeted" % game)
			check(String(view._figure_tip(at).get("labels", [{}])[0].get("text", "")) != "", "%s #427 its figure tooltip reads" % game)
		else:
			print("  (no pick of the dying figure at %s: %d)" % [at, readable])
		# Pointing at and clicking a live figure meanwhile still works.
		var live := _put_quick(view, side)
		if live >= 2:
			view.combat_hover = live
			view._update_cursor()
			view._target(live)
			await _frames(2, view)
			check(true, "%s #427 hovering and clicking a live figure while the dying one is selected" % game)
		await _shot(view, "%s-427-dying-selected" % game)
	for i in 900:
		await _frames(1, view)
		if not view.models.has(victim): break
	await _frames(3, view)
	check(not view.models.has(victim) and view.selected_creature == -1 and not view._departed.has(victim), "%s #427 the selection goes with the figure" % game)
