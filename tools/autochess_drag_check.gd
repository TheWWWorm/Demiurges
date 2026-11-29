extends SceneTree
## Drag and drop on the autochess screen (second game), driven by real
## pointer press, motion and release events through the viewport:
## - a shop offer dragged onto a reserve slot, onto a creature or onto the
##   ground is bought (onto the ground: and stands there); without the
##   ether, or with the army and the reserves full, it changes nothing and
##   says why;
## - a reserve creature dragged onto another slot moves there (an occupied
##   one: they change slots), onto a creature on the board they change
##   places, onto the ground it is deployed there, onto the sell area or the
##   shop it is sold; onto the enemy half, or onto the ground during a
##   battle, nothing changes and the refusal shows;
## - a creature on the board dragged onto the ground moves there (too close
##   to another: refused), onto an empty reserve slot it goes there, onto an
##   occupied one or onto another creature they change places, onto the sell
##   area it is sold; while it is held the sell area shows with its price
##   and is framed as the place it would land;
## - an artifact dragged onto a creature (on the board or in the reserves)
##   is carried by it, dragged back onto the artifacts list it is spare
##   again, dropped on the ground it stays where it was;
## - the right button, Esc or a drop on another panel puts a held thing back
##   and clicks nothing; the click flows (select, then a place) still work,
##   and swap a creature on the board with a taken slot or another creature
##   as the drags do;
## - the held picture hangs beside the pointer, clear of the sell area.
##
##   godot --headless --path game --script ../tools/autochess_drag_check.gd
##   godot --path game --resolution 1600x900 --script ../tools/autochess_drag_check.gd -- --shots=<folder>
##
## Windowed with --shots, it saves frames mid-drag: over a reserve slot
## (drag_slot.png), over the ground (drag_ground.png), over the sell area
## (drag_sell.png) and an artifact over a creature (drag_item.png). Needs the
## second game's files (user://profiles.json, as set up by the game).

var failures: Array[String] = []
var screen: ELAutochessScreen
var game: ELAutochessMatch
var own: ELAutochessCompany
var shots := ""

func check(ok: bool, what: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + what)
	if not ok: failures.append(what)

func _arg(name: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--" + name + "="): return arg.split("=", true, 1)[1]
	return fallback

func _initialize() -> void:
	_run.call_deferred()

func _profile() -> ELProfile:
	var paths: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json")) if FileAccess.file_exists("user://profiles.json") else null
	if paths is not Dictionary or not paths.has("el2"): return null
	var profile := ELProfile.new()
	if not profile.mount("el2", String(paths.el2)): return null
	return profile

func _run() -> void:
	var profile := _profile()
	if profile == null:
		print("SKIP: no el2 files configured (user://profiles.json)")
		quit(0)
		return
	shots = _arg("shots", "")
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	screen = ELAutochessScreen.new()
	root.add_child(screen)
	screen.build(profile, ELSettings.new().values)
	game = ELAutochessMatch.new()
	game.auto_save = false
	var seats: Array[String] = ["human"]
	for player in ELAutochessRules.PLAYER_COUNT - 1: seats.append("computer")
	game.begin(profile, 777, ELAutochessCharacters.choices(profile)[0], seats)
	screen.show_match(game, 0, null)
	for i in 5: await process_frame
	own = screen.company()
	await _offers()
	await _reserves()
	await _field()
	await _items()
	await _cancels()
	await _clicks()
	await _click_swaps()
	await _battle()
	print("AUTOCHESS DRAG: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

# --- Set-up ---------------------------------------------------------------------

## A fresh army: `fielded` creatures on the board, `reserves` in the
## reserves (slots from 0), each of a different line so nothing combines,
## enough ether and a full set of offers.
func _army(fielded: Array[Vector2], reserves: int, ether := 99) -> void:
	own.army.clear()
	own.items.clear()
	own.clear_undo()
	own.training = 40
	own.ether = ether
	var line := 0
	for point: Vector2 in fielded:
		var entry := own._recruit(line, 0, ELAutochessRules.tier(line))
		entry.deployed = true
		entry.point = [point.x, point.y]
		line += 1
	for slot in reserves:
		var entry := own._recruit(line, 0, ELAutochessRules.tier(line))
		entry.bench_slot = slot
		line += 1
	own.roll_shop(false)
	# Offers of lines the army does not hold, so a purchase never combines.
	for index in own.shop.size(): own.shop[index] = {"family": line + index, "rank": 0, "locked": false}
	screen._selected.clear()
	screen._message.text = ""
	game.changed.emit()
	screen._refresh()
	for i in 30: await process_frame

func _fielded_uids() -> Array[int]:
	var result: Array[int] = []
	for entry: Dictionary in own.army:
		if entry.deployed: result.append(int(entry.uid))
	return result

func _state() -> String:
	return JSON.stringify(own.snapshot())

func _point_of(uid: int) -> Vector2:
	var entry := own.unit(uid)
	return Vector2(float(entry.point[0]), float(entry.point[1]))

# --- Pointer ----------------------------------------------------------------------

func _motion(at: Vector2, held := true) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)

func _button(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
	root.push_input(event, true)

func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)

## Presses at `from`, travels to `to` and (unless `release` is false) lets go
## there; `during` runs with the pointer over `to`, still held.
func _drag(from: Vector2, to: Vector2, during := Callable(), release := true) -> void:
	_motion(from, false)
	await process_frame
	_button(from, true)
	await process_frame
	for step in 8:
		_motion(from.lerp(to, (step + 1) / 8.0))
		await process_frame
	if during.is_valid(): await during.call()
	if release: _button(to, false)
	for i in 3: await process_frame

func _click(at: Vector2) -> void:
	_motion(at, false)
	await process_frame
	_button(at, true)
	await process_frame
	_button(at, false)
	for i in 3: await process_frame

func _centre(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)

## The screen point of a creature on the board, one the pointer picks it at,
## once its figure is built and has appeared (a summon shows it at its cue).
func _unit_at(uid: int) -> Vector2:
	for wait in 400:
		for row: Dictionary in screen.board.preparation_rows(own.army):
			if int(row.uid) != uid or not row.model.visible: continue
			var outline := screen.board.screen_rect(screen.camera, row.model)
			for lift: float in [0.5, 0.35, 0.65, 0.2]:
				var at := Vector2(outline.get_center().x, outline.end.y - outline.size.y * lift)
				var hit := screen.board.pick(screen.camera, at)
				if not hit.is_empty() and int(hit.uid) == uid and not screen._over_interface(at): return at
		await process_frame
	return Vector2(-1000, -1000)

## The screen point over board point `point`, checked to land back on it.
func _ground_at(point: Vector2) -> Vector2:
	var at := screen.camera.unproject_position(screen.board.world(point))
	return at

## A board point in your half, clear of the interface and of creatures.
func _free_ground(near := Vector2(-8.0, 0.0)) -> Vector2:
	var best := Vector2.INF
	for x in range(-12, -3):
		for y in range(-8, 9):
			var point := Vector2(x, y)
			if _clear(point) and own.spacing_error(-1, point).is_empty() and (best == Vector2.INF or point.distance_to(near) < best.distance_to(near)): best = point
	return best

## Board point `point` is in your half and its screen point is over neither
## the interface nor a creature.
func _clear(point: Vector2) -> bool:
	if not ELAutochessRules.DEPLOY.has_point(point): return false
	var at := _ground_at(point)
	return not screen._over_interface(at) and screen.board.pick(screen.camera, at).is_empty() and screen.board.ground_point(screen.camera, at).distance_to(point) < 0.2

func _shot(name: String) -> void:
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name))
	print("saved ", shots.path_join(name))

## The refusal shown for an English rule message.
func _said(text: String) -> bool:
	return screen._message.text == screen._t(text)

# --- Cases ------------------------------------------------------------------------

func _offers() -> void:
	await _army([Vector2(-6, 0)], 2)
	var slot := 4
	var count := own.army.size()
	var ether := own.ether
	var cost := own.offer_cost(own.shop[0])
	var code := ELAutochessRules.form(int(own.shop[0].family), 0)
	await _drag(_centre(screen._offers[0]), _centre(screen._reserves[slot]), func():
		check(String(screen._carry_aim.place) == "slot" and bool(screen._carry_aim.ok), "an offer held over a reserve slot frames it as a place it can go")
		_check_clear("a reserve slot")
		await _shot("drag_slot.png"))
	check(own.army.size() == count + 1 and own.ether == ether - cost and own.army.any(func(e: Dictionary) -> bool: return String(e.code) == code), "an offer dragged onto a reserve slot is bought")
	check(screen._carry.is_empty() and not is_instance_valid(screen._carry_icon), "the held picture goes once the offer is dropped")
	# Onto a creature on the board: bought.
	await _army([Vector2(-6, 0)], 1)
	count = own.army.size()
	await _drag(_centre(screen._offers[1]), await _unit_at(_fielded_uids()[0]))
	check(own.army.size() == count + 1, "an offer dragged onto a creature on the board is bought")
	# Onto the ground: bought and stands at the drop.
	await _army([Vector2(-6, 0)], 1)
	var point := _free_ground(Vector2(-10, -5))
	var fresh := own.next_uid
	await _drag(_centre(screen._offers[2]), _ground_at(point), func():
		check(String(screen._carry_aim.place) == "ground" and bool(screen._carry_aim.ok), "an offer held over free ground marks it as a place it can go")
		await _shot("drag_ground.png"))
	check(not own.unit(fresh).is_empty() and bool(own.unit(fresh).deployed) and _point_of(fresh).distance_to(point) < 0.6, "an offer dragged onto the ground is bought and stands there (%s, wanted %s)" % [_point_of(fresh) if not own.unit(fresh).is_empty() else "none", point])
	# Without the ether: nothing changes.
	await _army([Vector2(-6, 0)], 1, 0)
	var before := _state()
	await _drag(_centre(screen._offers[0]), _centre(screen._reserves[3]), func():
		check(String(screen._carry_aim.place) == "slot" and not bool(screen._carry_aim.ok), "an offer held without the ether frames the slot as refused"))
	check(_state() == before and _said("Not enough ether."), "an offer dropped without the ether is not bought and says why (%s)" % screen._message.text)
	# Army and reserves full: nothing changes.
	await _army([], 0)
	var full: Array[Vector2] = []
	for i in own.capacity(): full.append(Vector2(-12 + (i % 3) * 3, -8 + (i / 3) * 3))
	await _army(full, ELAutochessRules.BENCH_LIMIT)
	before = _state()
	await _drag(_centre(screen._offers[0]), _centre(screen._reserves[0]))
	check(_state() == before and _said("Reserves full. Deploy or sell a creature first."), "an offer dropped with the reserves full is not bought and says why (%s)" % screen._message.text)

func _reserves() -> void:
	await _army([Vector2(-6, 0)], 2)
	var slots := own.reserve_slots()
	var first := int(slots[0].uid)
	var second := int(slots[1].uid)
	await _drag(_centre(screen._reserves[0]), _centre(screen._reserves[5]))
	check(int(own.reserve_slots()[5].get("uid", -1)) == first and own.reserve_slots()[0].is_empty(), "a reserve creature dragged onto an empty slot moves there")
	await _drag(_centre(screen._reserves[5]), _centre(screen._reserves[1]))
	check(int(own.reserve_slots()[1].get("uid", -1)) == first and int(own.reserve_slots()[5].get("uid", -1)) == second, "a reserve creature dragged onto an occupied slot changes slots with it")
	# Onto a creature on the board: they change places.
	var fielded := _fielded_uids()[0]
	var spot := _point_of(fielded)
	await _drag(_centre(screen._reserves[1]), await _unit_at(fielded))
	check(bool(own.unit(first).deployed) and _point_of(first) == spot and not bool(own.unit(fielded).deployed), "a reserve creature dragged onto a creature on the board takes its place")
	# Onto the ground: deployed there.
	var point := _free_ground(Vector2(-10, 5))
	await _drag(_centre(screen._reserves[5]), _ground_at(point))
	check(bool(own.unit(second).deployed) and _point_of(second).distance_to(point) < 0.6, "a reserve creature dragged onto the ground is deployed there")
	# Onto the enemy half: refused.
	await _army([Vector2(-6, 0)], 1)
	var before := _state()
	await _drag(_centre(screen._reserves[0]), _ground_at(Vector2(6, 0)), func():
		check(String(screen._carry_aim.place) == "ground" and not bool(screen._carry_aim.ok), "a reserve creature held over the enemy half marks it as refused"))
	check(_state() == before and _said("Deploy inside your half of the battlefield."), "a reserve creature dropped on the enemy half stays and says why (%s)" % screen._message.text)
	# Onto the sell area, and onto the shop: sold.
	var uid := int(own.reserve_slots()[0].uid)
	var ether := own.ether
	var value := own.sale_value(own.unit(uid))
	await _drag(_centre(screen._reserves[0]), _centre(screen._sell_target), func():
		check(screen._sell_target.visible and String(screen._carry_aim.place) == "sell" and int(screen._carry_aim.price) == value, "a held reserve creature shows the sell area with its price"))
	check(own.unit(uid).is_empty() and own.ether == ether + value, "a reserve creature dragged onto the sell area is sold")
	check(not screen._sell_target.visible, "the sell area hides again after the drop")
	await _army([Vector2(-6, 0)], 1)
	uid = int(own.reserve_slots()[0].uid)
	ether = own.ether
	await _drag(_centre(screen._reserves[0]), _centre(screen._offers[2]))
	check(own.unit(uid).is_empty() and own.ether > ether, "a reserve creature dragged onto the shop is sold")

func _field() -> void:
	await _army([Vector2(-6, 0), Vector2(-6, -4)], 1)
	var uids := _fielded_uids()
	var a := uids[0]
	var b := uids[1]
	var point := _free_ground(Vector2(-10, 4))
	check(not screen._sell_target.visible, "the sell area is hidden with nothing selected or held")
	await _drag(await _unit_at(a), _ground_at(point))
	check(bool(own.unit(a).deployed) and _point_of(a).distance_to(point) < 0.6, "a creature on the board dragged onto the ground moves there")
	check(screen._selected.is_empty(), "a drag on the board selects nothing")
	# Too close to another: refused.
	var before := _state()
	var near := Vector2.INF
	for turn in 16:
		var candidate := _point_of(b) + Vector2.from_angle(TAU * turn / 16.0) * 1.0
		if _clear(candidate):
			near = candidate
			break
	if near == Vector2.INF: check(false, "a spot next to a creature, clear of its figure on screen")
	else:
		await _drag(await _unit_at(a), _ground_at(near), func():
			check(String(screen._carry_aim.place) == "ground" and not bool(screen._carry_aim.ok), "a creature held too close to another marks the spot as refused"))
		check(_state() == before and _said("Leave more space between creatures."), "a creature dropped too close to another stays and says why (%s)" % screen._message.text)
	# Onto another creature: they change places.
	var spot_a := _point_of(a)
	var spot_b := _point_of(b)
	await _drag(await _unit_at(a), await _unit_at(b), func():
		check(String(screen._carry_aim.place) == "unit" and bool(screen._carry_aim.ok), "a creature held over another frames it"))
	check(_point_of(a) == spot_b and _point_of(b) == spot_a, "a creature dragged onto another changes places with it")
	# Onto an empty reserve slot, then one onto that occupied slot.
	await _drag(await _unit_at(a), _centre(screen._reserves[6]))
	check(not bool(own.unit(a).deployed) and int(own.reserve_slots()[6].get("uid", -1)) == a, "a creature on the board dragged onto an empty reserve slot goes there")
	var spot := _point_of(b)
	await _drag(await _unit_at(b), _centre(screen._reserves[6]))
	check(not bool(own.unit(b).deployed) and int(own.reserve_slots()[6].get("uid", -1)) == b and bool(own.unit(a).deployed) and _point_of(a) == spot, "a creature on the board dragged onto an occupied slot changes places with it")
	# Onto the sell area, price shown while held.
	var ether := own.ether
	var value := own.sale_value(own.unit(a))
	await _drag(await _unit_at(a), _centre(screen._sell_target), func():
		check(screen._sell_target.visible and screen._sell_target.text.contains(str(value)), "a held creature on the board shows the sell area with its price")
		check(String(screen._carry_aim.place) == "sell" and bool(screen._carry_aim.ok) and int(screen._carry_aim.price) == value, "the sell area is framed as the place it would land")
		check(screen.cursor_name == "grap2", "the held creature shows the grabbing pointer")
		_check_clear("the sell area")
		var icon := _picture_rect()
		check(not icon.intersects(screen._rect_of(screen._sell_target)), "the held picture hangs clear of the sell area and its label")
		await _shot("drag_sell.png"))
	check(own.unit(a).is_empty() and own.ether == ether + value, "a creature on the board dragged onto the sell area is sold")

func _items() -> void:
	await _army([Vector2(-6, 0)], 1)
	var kinds := ELAutochessArtifacts.RULES.keys()
	for i in 2:
		own.items.append({"uid": own.next_item_uid, "kind": String(kinds[i]), "unit_uid": 0})
		own.next_item_uid += 1
	screen._refresh()
	for i in 3: await process_frame
	var fielded := _fielded_uids()[0]
	var reserve := int(own.reserve_slots()[0].uid)
	var circle: Control = screen._items.get_child(0)
	var first := int(own.items[0].uid)
	await _drag(_centre(circle), await _unit_at(fielded), func():
		check(String(screen._carry_aim.place) == "unit" and bool(screen._carry_aim.ok), "an artifact held over a creature frames it")
		_check_clear("a creature")
		await _shot("drag_item.png"))
	check(own.item_for(fielded) == String(kinds[0]), "an artifact dragged onto a creature on the board is carried by it")
	await process_frame
	await _drag(_centre(screen._items.get_child(1)), _centre(screen._reserves[0]))
	check(own.item_for(reserve) == String(kinds[1]), "an artifact dragged onto a reserve creature is carried by it")
	await process_frame
	var before := _state()
	await _drag(_centre(screen._items.get_child(0)), _ground_at(_free_ground()))
	check(_state() == before, "an artifact dropped on the ground stays where it was")
	await _drag(_centre(screen._items.get_child(0)), _centre(screen._items.get_child(1)))
	check(own.item_for(fielded).is_empty() and own.items.any(func(i: Dictionary) -> bool: return int(i.uid) == first and int(i.unit_uid) == 0), "an artifact dragged back onto the artifacts list is spare again")

func _cancels() -> void:
	await _army([Vector2(-6, 0)], 1)
	var before := _state()
	var uid := _fielded_uids()[0]
	await _drag(await _unit_at(uid), _ground_at(_free_ground()), func():
		_button(_ground_at(_free_ground()), true, MOUSE_BUTTON_RIGHT)
		await process_frame
		_button(_ground_at(_free_ground()), false, MOUSE_BUTTON_RIGHT)
		await process_frame)
	check(_state() == before and screen._selected.is_empty() and not is_instance_valid(screen._carry_icon), "the right button puts a held creature back and the release clicks nothing")
	await _drag(_centre(screen._reserves[0]), _ground_at(_free_ground()), func():
		_key(KEY_ESCAPE)
		await process_frame)
	check(_state() == before and screen._selected.is_empty() and not screen._modal.visible, "Esc puts a held reserve creature back (and opens no menu)")
	await _drag(_centre(screen._reserves[0]), _centre(screen._round_panel))
	check(_state() == before, "a reserve creature dropped on another panel stays")
	await _drag(_centre(screen._offers[0]), _centre(screen._round_panel))
	check(_state() == before, "an offer dropped on another panel is not bought")

func _clicks() -> void:
	await _army([Vector2(-6, 0)], 1)
	var uid := int(own.reserve_slots()[0].uid)
	await _click(_centre(screen._reserves[0]))
	check(String(screen._selected.get("kind", "")) == "reserve", "a click still selects a reserve creature")
	var point := _free_ground(Vector2(-10, 5))
	await _click(_ground_at(point))
	check(bool(own.unit(uid).deployed) and _point_of(uid).distance_to(point) < 0.6, "a click on the ground still deploys it")
	await _click(await _unit_at(uid))
	check(String(screen._selected.get("kind", "")) == "field" and int(screen._selected.uid) == uid, "a click still selects a creature on the board")
	var ether := own.ether
	await _click(_centre(screen._sell_target))
	check(own.unit(uid).is_empty() and own.ether > ether, "the sell area still sells the selected creature on a click")
	var count := own.army.size()
	await _click(_centre(screen._offers[0]))
	check(own.army.size() == count + 1, "a click on an offer still buys it")

## Click a creature on the board, then a taken reserve slot or another
## creature: they change places, as the drags do.
func _click_swaps() -> void:
	await _army([Vector2(-6, 0), Vector2(-6, -4)], 1)
	var uids := _fielded_uids()
	var a := uids[0]
	var b := uids[1]
	var resting := int(own.reserve_slots()[0].uid)
	var spot_a := _point_of(a)
	var spot_b := _point_of(b)
	await _click(await _unit_at(a))
	await _click(await _unit_at(b))
	check(_point_of(a) == spot_b and _point_of(b) == spot_a and screen._selected.is_empty(), "click a creature, then another: they change places")
	await _click(await _unit_at(a))
	await _click(_centre(screen._reserves[0]))
	check(not bool(own.unit(a).deployed) and int(own.reserve_slots()[0].get("uid", -1)) == a and bool(own.unit(resting).deployed) and _point_of(resting) == spot_b, "click a creature, then a taken reserve slot: they change places")
	await _click(_centre(screen._reserves[0]))
	await _click(_centre(screen._reserves[3]))
	check(int(own.reserve_slots()[3].get("uid", -1)) == a, "click a reserve creature, then an empty slot: it moves there")

## The held picture's outline in viewport points.
func _picture_rect() -> Rect2:
	return screen._rect_of(screen._carry_icon) if is_instance_valid(screen._carry_icon) else Rect2()

func _check_clear(place: String) -> void:
	var icon := _picture_rect()
	var at: Vector2 = screen._carry_aim.at
	check(icon.size != Vector2.ZERO and not icon.grow(4.0).has_point(at), "the held picture hangs beside the pointer over %s, not on it" % place)

func _battle() -> void:
	await _army([Vector2(-6, 0)], 2)
	game.start_fight()
	for i in 10: await process_frame
	var before := _state()
	await _drag(_centre(screen._reserves[0]), _ground_at(_free_ground()))
	check(_state() == before and _said("Arrange your army between battles."), "a reserve creature dropped on the ground during a battle stays and says why (%s)" % screen._message.text)
	var uid := int(own.reserve_slots()[1].uid)
	await _drag(_centre(screen._reserves[1]), _centre(screen._sell_target))
	check(own.unit(uid).is_empty(), "a reserve creature can still be sold by dragging during a battle")
