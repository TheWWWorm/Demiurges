class_name ELThronesPanel
extends ELAutochessHud.Frame
## What a chosen building of Four Thrones is and what it can be told, as in
## Warcraft: its health and work at the top, then a grid of commands. A castle
## learns and grows, a barracks holds its creatures, a tower is raised. Of other
## people's buildings it shows what they are, and who a barracks sends.

signal ordered(op: String, args: Array)
signal place_pressed(place: int)
signal place_hovered(place: int)
## The pointer is on a command: its title, text and what it asks for; empty when
## it leaves.
signal explained(row: Dictionary)
signal hire_asked

const H := preload("res://src/autochess/hud.gd")
const P := preload("res://src/autochess/thrones_parts.gd")
const R := preload("res://src/autochess/thrones_rules.gd")
const WIDE := 338.0
## Cards of the original game that fit what a building learns or is given.
const ICONS := {"blades": "MGHT", "armour": "STSK", "vigour": "STRG", "lore": "LFGR", "trade": "MNTP", "masonry": "SNHG", "frenzy": "IMML", "gales": "FURY",
	"sap": "TNSA", "aegis": "TGSK", "castle": "SNRG", "house": "GSWR", "rebuild": "CANV", "tower": "RKWL"}
const ROMAN := ["I", "II", "III", "IV", "V"]
const HELP := {
	"mine": "Whoever holds this mine gets %.1f gold a second. Bring it down to take it.",
	"watch": "This watchtower shoots at the enemies of whoever holds it. Bring it down to take it.",
	"lair": "Out of this portal one of the Pale joins every wave of its owner's middle barracks. Bring it down to take it."}

## One command: a card's picture, its level and its price.
class Command extends Button:
	var picture: Texture2D
	var level := ""
	var price := -1
	var note := ""
	## Under way or waiting: how much is done (-1: not).
	var share := -1.0
	var short := false
	func _init() -> void:
		custom_minimum_size = Vector2(60, 76)
		ELThronesParts.bare(self)
	func _draw() -> void:
		var font := get_theme_default_font()
		var box := Rect2(0, 0, 60, 60)
		var able := not disabled
		draw_rect(box, Color(0.03, 0.04, 0.045, 0.95))
		if picture != null: draw_texture_rect(picture, box.grow(-2), false, Color.WHITE if able else Color(0.42, 0.42, 0.46))
		var edge := ELAutochessHud.GOLD if is_hovered() and able else Color("8f7c4f") if able else Color("4b4f4a")
		draw_rect(box.grow(-1), edge, false, 2.0)
		if share >= 0.0:
			draw_rect(Rect2(2, 2 + 56 * share, 56, 56 * (1.0 - share)), Color(0.02, 0.03, 0.04, 0.55))
			draw_rect(box.grow(-1), ELAutochessHud.ETHER, false, 2.0)
		if not level.is_empty():
			var wide := font.get_string_size(level, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_rect(Rect2(57 - wide - 6, 43, wide + 6, 15), Color(0.02, 0.03, 0.035, 0.85))
			draw_string(font, Vector2(57 - wide - 3, 55), level, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ELAutochessHud.PAPER)
		if price < 0:
			ELAutochessHud.centered(self, font, note, Vector2(30, 74), 11, ELAutochessHud.PAPER if able else ELAutochessHud.MUTED, 4)
			return
		var across := font.get_string_size(str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		ELThronesParts.coin(self, Vector2(30 - across * 0.5 - 2, 69.5), 5.0, able)
		ELAutochessHud.centered(self, font, str(price), Vector2(37, 74), 13, ELAutochessHud.SHORT if short else ELAutochessHud.COIN if able else ELAutochessHud.MUTED, 4)


var war: ELThronesWar
var me := 0
var profile: ELProfile
var portraits: ELAutochessPortraits
var texts := Callable()
## The chosen building: what it is, whose, and which barracks, tower or outpost.
var kind := ""
var side := -1
var which := 0
var road_names: Array = []
var places: Array[ELThronesParts.Place] = []
var commands := {}
var _box: VBoxContainer
var _title: Label
var _owner: Label
var _life: Control
var _stats: Label
var _help: Label
var _work: Control
var _queue: HBoxContainer
var _row: Control
var _marks: HBoxContainer
var _grid: GridContainer
var _key := ""
var _queue_key := ""
var _marks_key := ""

func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_box = VBoxContainer.new()
	_box.custom_minimum_size.x = WIDE - 24.0
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	var top := HBoxContainer.new()
	_box.add_child(top)
	_title = H.label(top, "", 19, H.GOLD, true)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	_owner = H.label(top, "", 13, H.MUTED)
	_life = Control.new()
	_life.custom_minimum_size = Vector2(0, 18)
	_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_life.draw.connect(_draw_life)
	_box.add_child(_life)
	_stats = H.label(_box, "", 13, H.MUTED)
	_help = H.wrap(_box, "", 14)
	_work = Control.new()
	_work.custom_minimum_size = Vector2(0, 30)
	_work.draw.connect(_draw_work)
	_work.mouse_filter = Control.MOUSE_FILTER_STOP
	_work.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: _call_off_first())
	_box.add_child(_work)
	_queue = HBoxContainer.new()
	_queue.add_theme_constant_override("separation", 5)
	_box.add_child(_queue)
	_row = Control.new()
	_row.custom_minimum_size = Vector2(0, 68)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_box.add_child(_row)
	for n in R.MAX_PLACES:
		var place := P.Place.new()
		place.scale = Vector2.ONE * 1.22
		place.position = Vector2(2 + n * 63, 0)
		place.pressed.connect(func() -> void: place_pressed.emit(n))
		place.mouse_entered.connect(func() -> void: place_hovered.emit(n))
		place.mouse_exited.connect(func() -> void: place_hovered.emit(-1))
		_row.add_child(place)
		places.append(place)
	_marks = HBoxContainer.new()
	_marks.add_theme_constant_override("separation", 5)
	_box.add_child(_marks)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 3)
	_grid.add_theme_constant_override("v_separation", 5)
	_box.add_child(_grid)
	hide()

func t(text: String) -> String:
	return String(texts.call(text))

## ------------------------------------------------------------------ choosing

func choose(what: String, whose: int, number := 0) -> void:
	kind = what
	side = whose
	which = number
	_key = ""
	show()
	refresh()

func close() -> void:
	kind = ""
	_key = ""
	hide()

func is_mine() -> bool:
	return kind in ["castle", "barracks", "tower"] and side == me and war != null and war.players[me].alive

## The building in the fight, -1 while it lies in ruins.
func id() -> int:
	if war == null: return -1
	match kind:
		"castle": return war.players[side].castle
		"barracks": return war.players[side].houses[which].id
		"tower": return war.players[side].houses[which].tower
		"": return -1
	return war.outposts[which].id

## What a fighter of the field is to this panel: [kind, side, number], or [].
static func known(source: ELThronesWar, number: int) -> Array:
	for index in R.SIDES:
		var p := source.players[index]
		if p.castle == number: return ["castle", index, 0]
		for barracks in R.BARRACKS:
			if p.houses[barracks].id == number: return ["barracks", index, barracks]
			if p.houses[barracks].tower == number: return ["tower", index, barracks]
	for n in source.outposts.size():
		if source.outposts[n].id == number: return [source.outposts[n].kind, source.outposts[n].owner, n]
	return []

static func name_of(what: String) -> String:
	return {"castle": "Castle", "barracks": "Barracks", "tower": "Tower", "mine": "Ruby mine", "watch": "Watchtower", "lair": "Portal of the Pale"}.get(what, "")

## ------------------------------------------------------------------ showing

func _house() -> ELThronesWar.House:
	return war.players[side].houses[which]

## `highlight`, `asking` and `held` are as for the places of a barracks: the line
## to light up, the colour every place waits in, and the place being moved.
func refresh(highlight := -1, asking := Color(0, 0, 0, 0), held := -1) -> void:
	if kind.is_empty() or war == null: return
	if kind in R.OUTPOSTS: side = war.outposts[which].owner
	if side < R.SIDES and not war.players[side].alive:
		close()
		return
	var fresh := "%s|%d|%d|%s" % [kind, side, which, is_mine()]
	if fresh != _key:
		_key = fresh
		_queue_key = ""
		_marks_key = ""
		_build()
	edge = H.GOLD if is_mine() else ELThronesView.tint_of(war, side)
	var u := war.battle.unit(id())
	var level := 0
	match kind:
		"castle": level = war.players[side].castle_level
		"barracks": level = _house().room - R.PLACES_AT_START
		"tower": level = _house().tower_level
	_title.text = t(name_of(kind)) + (" " + ROMAN[level] if kind in ["castle", "barracks", "tower"] else "")
	_life.queue_redraw()
	_stats.visible = u != null
	if u != null:
		_stats.text = t("Defense %d") % roundi(u.defense) + ("    " + t("Attack %d every %.1f s") % [roundi(u.damage), u.interval] if u.damage > 0.0 else "")
		if kind == "barracks": _stats.text += "    " + t("Next wave in %d s") % ceili(_house().send_left)
	_work.visible = is_mine() and _first() != null
	_work.queue_redraw()
	_work.tooltip_text = t("Click to call it off. You get the whole price back.")
	_row.visible = kind == "barracks"
	_marks.visible = kind == "barracks" and not _house().places.is_empty()
	if kind == "barracks": _show_places(highlight, asking if is_mine() else Color(0, 0, 0, 0), held)
	_show_queue()
	for key: String in commands: _show_command(key, commands[key])
	queue_redraw()
	size = Vector2(WIDE, 0)

func _build() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	commands.clear()
	_owner.text = ""
	_help.visible = kind in R.OUTPOSTS
	if _help.visible:
		_help.text = t(HELP[kind])
		if kind == "mine": _help.text = _help.text % float(R.OUTPOSTS.mine.income)
	if not is_mine():
		_grid.hide()
		return
	var keys: Array = []
	match kind:
		"castle":
			keys.append_array(R.research_of(war.players[me].color))
			keys.append_array(["castle", "hire"])
		"barracks": keys = ["house", "rebuild", "raise"]
		"tower": keys = ["raise"]
	_grid.visible = not keys.is_empty()
	for key: String in keys:
		var command := Command.new()
		command.picture = ELAutochessCharacters.portrait(profile, war.players[me].leader) if key == "hire" else profile.card_icon(ICONS["tower" if key == "raise" else key])
		command.pressed.connect(_press.bind(key))
		command.mouse_entered.connect(func() -> void: explained.emit(_explain(key)))
		command.mouse_exited.connect(func() -> void: explained.emit({}))
		_grid.add_child(command)
		commands[key] = command

func _press(key: String) -> void:
	match key:
		"hire": hire_asked.emit()
		"house": ordered.emit("add_place", [which])
		"rebuild": ordered.emit("rebuild", [which])
		"raise": ordered.emit("improve_tower", [which])
		_: ordered.emit("study", [key])
	explained.emit(_explain(key))

func _show_command(key: String, command: Command) -> void:
	var p := war.players[me]
	var house := p.houses[which]
	command.level = ""
	command.share = -1.0
	command.note = ""
	var open := true
	match key:
		"hire":
			command.visible = p.heroes.size() < R.HEROES_MOST
			command.price = war.hire_price(me)
		"house":
			command.visible = house.id >= 0
			command.price = war.place_price(me, which)
			command.level = ROMAN[house.room - R.PLACES_AT_START]
			if house.work != null: command.share = 1.0 - house.work.left / house.work.total
			open = house.work == null
		"rebuild":
			command.visible = house.id < 0
			command.price = R.REBUILD_PRICE
			if house.work != null: command.share = 1.0 - house.work.left / house.work.total
			open = house.work == null
		"raise":
			# A tower that stands has its own panel; a fallen one is built from here.
			command.visible = kind == "tower" or house.tower < 0
			command.price = war.tower_price(me, which)
			command.level = ROMAN[house.tower_level] if house.tower >= 0 else "—"
			if house.tower_work != null: command.share = 1.0 - house.tower_work.left / house.tower_work.total
			open = house.tower_work == null
		_:
			var have := p.castle_level if key == "castle" else war.level_of(me, key)
			command.price = war.study_price(me, key)
			command.level = ROMAN[have] if key == "castle" else "%d/%d" % [have, int(R.RESEARCH[key].levels)]
			for n in p.queue.size():
				if p.queue[n].what != key: continue
				command.share = 1.0 - p.queue[n].left / p.queue[n].total if n == 0 else 0.0
				break
			if key != "castle" and command.price >= 0 and R.castle_needed(war.planned(me, key) + 1) > war.planned(me, "castle"):
				open = false
				command.note = t("Castle %s") % ROMAN[R.castle_needed(war.planned(me, key) + 1)]
				command.price = -1
			if p.queue.size() > R.QUEUE: open = false
	if command.price < 0 and command.note.is_empty(): command.note = t("done")
	command.short = open and command.price > p.gold
	command.disabled = not open or command.price < 0 or command.short
	command.queue_redraw()

## ------------------------------------------------------------------ texts

static func _amount(rule: Dictionary, level: int) -> String:
	if rule.has("defense"): return "%d" % roundi(float(rule.defense) * level)
	if rule.has("income"): return ("%.2f" % (float(rule.income) * level)).trim_suffix("0")
	var share := float(rule.get("more", rule.get("regen", rule.get("shield", 0.0)))) * level * 100.0
	return ("%.1f" % share).trim_suffix(".0") + "%"

func _explain(key: String) -> Dictionary:
	var p := war.players[me]
	var house := p.houses[which]
	var row := {"key": key, "title": "", "lines": [], "price": -1, "seconds": 0.0, "why": ""}
	match key:
		"hire":
			row.title = t("Call a hero" if p.heroes.is_empty() else "Call a second hero")
			row.lines = [t("A hero rides down the road you choose, leaps from the saddle to fight with spells, and grows with every battle.")]
			row.price = war.hire_price(me)
		"house":
			row.price = war.place_price(me, which)
			row.title = t("Raise the barracks")
			row.lines = [t("One more place for another line of creatures, and %d more health.") % roundi(R.HOUSE_HEALTH_LEVEL)]
			if row.price < 0: row.why = t("This barracks is as large as it gets.")
			else: row.seconds = R.PLACE_TIMES[house.room - R.PLACES_AT_START]
		"rebuild":
			row.title = t("Rebuild")
			row.lines = [t("In ruins: only half of its places send creatures. It can rise again when no enemy is near.")]
			row.price = R.REBUILD_PRICE
			row.seconds = R.REBUILD_TIME
		"raise":
			row.price = war.tower_price(me, which)
			row.title = t("Raise the tower") if house.tower >= 0 else t("Build the tower anew")
			row.lines = [t("The tower of this road shoots at whoever comes near.") if row.price < 0 or house.tower < 0 else t("More health, attack and defense for the tower of this road.")]
			if row.price < 0: row.why = t("This tower is as strong as it gets.")
			else: row.seconds = R.TOWER_TIMES[house.tower_level if house.tower >= 0 else 0]
		"castle":
			row.price = war.study_price(me, key)
			row.title = t("Raise the castle")
			row.lines = [t("More health and attack for the castle. Its second level opens levels 3 and 4 of every research, its third the fifth.")]
			if row.price < 0: row.why = t("The castle is as strong as it gets.")
			else: row.seconds = war.study_seconds(me, key)
		_:
			var rule: Dictionary = R.RESEARCH[key]
			var have := war.level_of(me, key)
			var next := war.planned(me, key) + 1
			row.title = t(String(rule.name))
			if have > 0: row.lines.append(t("Now:") + " " + t(String(rule.help)) % _amount(rule, have))
			if next <= int(rule.levels):
				row.lines.append(t("Level %d:") % next + " " + t(String(rule.help)) % _amount(rule, next))
				row.price = war.study_price(me, key)
				row.seconds = war.study_seconds(me, key)
				if R.castle_needed(next) > war.planned(me, "castle"): row.why = t("Needs the castle at level %s.") % ROMAN[R.castle_needed(next)]
			else: row.why = t("There is nothing more to learn here.")
	return row

## ------------------------------------------------------------------ work

func _first() -> ELThronesWar.Work:
	match kind:
		"castle": return war.players[me].queue[0] if not war.players[me].queue.is_empty() else null
		"barracks": return _house().work
		"tower": return _house().tower_work
	return null

func _call_off_first() -> void:
	ordered.emit("call_off", [-1 if kind == "castle" else which if kind == "barracks" else which + R.BARRACKS, 0])

func title_of(work: String) -> String:
	match work:
		"house": return t("Raise the barracks")
		"castle": return t("Raise the castle")
		"rebuild": return t("Rebuild")
		"tower": return t("Raise the tower")
	return t(String(R.RESEARCH[work].name))

func _draw_work() -> void:
	var work := _first()
	if work == null: return
	var picture := profile.card_icon(ICONS[work.what])
	_work.draw_texture_rect(picture, Rect2(0, 1, 28, 28), false)
	_work.draw_rect(Rect2(0, 1, 28, 28), Color("8f7c4f"), false, 1.0)
	var font := get_theme_default_font()
	var wide := _work.size.x - 36.0
	var left := "%d %s" % [ceili(work.left), t("s")]
	var room := font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 6.0
	_work.draw_string(font, Vector2(36, 13), title_of(work.what), HORIZONTAL_ALIGNMENT_LEFT, wide - room, 13, H.PAPER)
	_work.draw_string(font, Vector2(36 + wide - room + 6, 13), left, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, H.GOLD)
	P.bar(_work, Rect2(37, 20, wide - 2, 7), 1.0 - work.left / work.total, H.ETHER)

## What waits behind the castle's work; a click calls it off.
func _show_queue() -> void:
	var waiting: Array = war.players[me].queue.slice(1) if kind == "castle" and is_mine() else []
	_queue.visible = not waiting.is_empty()
	var key := ",".join(waiting.map(func(work: ELThronesWar.Work) -> String: return work.what))
	if key == _queue_key: return
	_queue_key = key
	for child: Node in _queue.get_children(): child.queue_free()
	for n in waiting.size():
		var what: String = waiting[n].what
		var mark := Button.new()
		P.bare(mark)
		mark.custom_minimum_size = Vector2(30, 30)
		mark.tooltip_text = title_of(what) + "\n" + t("Click to call it off. You get the whole price back.")
		mark.draw.connect(func() -> void:
			mark.draw_texture_rect(profile.card_icon(ICONS[what]), Rect2(1, 1, 28, 28), false)
			mark.draw_rect(Rect2(1, 1, 28, 28), H.GOLD if mark.is_hovered() else Color("6b6450"), false, 1.0))
		mark.pressed.connect(func() -> void: ordered.emit("call_off", [-1, n + 1]))
		_queue.add_child(mark)

func _draw_life() -> void:
	var u := war.battle.unit(id())
	var wide := _life.size.x
	if u == null:
		H.centered(_life, get_theme_default_font(), t("In ruins"), Vector2(wide * 0.5, 14), 14, Color("e08a72"), 4)
		return
	var share := u.hp / maxf(1.0, u.max_hp)
	P.bar(_life, Rect2(1, 1, wide - 2, 16), share, P.health_color(share).darkened(0.18))
	H.centered(_life, get_theme_default_font(), "%d / %d" % [ceili(u.hp), ceili(u.max_hp)], Vector2(wide * 0.5, 14), 14, H.PAPER, 4)

## ------------------------------------------------------------------ places

func _show_places(highlight: int, asking: Color, held: int) -> void:
	var house := _house()
	var mine := is_mine()
	var army := []
	for n in places.size():
		var place := places[n]
		place.glow = Color(0, 0, 0, 0)
		place.disabled = false
		place.price = -1
		place.visible = n < house.room
		place.tooltip_text = ""
		if n < house.places.size():
			var row: ELThronesWar.Place = house.places[n]
			place.line = row.line
			place.copies = row.copies
			place.rank = R.rank_of(row.copies)
			place.portrait = portraits.texture(ELAutochessRules.form(row.line, place.rank))
			place.item = ELAutochessArtifacts.sized_icon(profile, row.item, 32, true) if not row.item.is_empty() else null
			if not row.item.is_empty(): place.item_accent = H.cost_accent(ELAutochessArtifacts.tier(row.item))
			if n == held: place.glow = H.PAPER
			elif asking.a > 0.0: place.glow = H.ACCENT if row.line == highlight else asking
			elif row.line == highlight: place.glow = H.ACCENT
			army.append({"deployed": true, "family": row.line})
		else:
			place.line = -1
			place.item = null
			if asking.a > 0.0: place.glow = asking
			if mine: place.tooltip_text = t("A free place for another line.")
		place.queue_redraw()
	_show_marks(army)
	if house.id >= 0 and not house.defenders.is_empty(): _stats.text += "    " + t("Walls %d/%d") % [house.defenders.size(), R.DEFENDERS]

func _show_marks(army: Array) -> void:
	var counts := ELAutochessAlliances.counts(profile, army)
	var key := str(counts)
	if key == _marks_key: return
	_marks_key = key
	for child: Node in _marks.get_children(): child.queue_free()
	for alliance: String in ELAutochessAlliances.ORDER:
		var count := int(counts[alliance])
		if count == 0: continue
		var level := ELAutochessAlliances.rank(alliance, count)
		var mark := TextureRect.new()
		mark.texture = ELAutochessAlliances.icon(profile, alliance)
		mark.custom_minimum_size = Vector2(20, 20)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.modulate = Color.WHITE if level > 0 else Color(0.5, 0.5, 0.5, 0.85)
		mark.tooltip_text = "%s %d/%d\n%s" % [t(String(ELAutochessAlliances.RULES[alliance].name)), count, ELAutochessAlliances.next_threshold(alliance, count), t(ELAutochessAlliances.effect(alliance, level))]
		_marks.add_child(mark)
		H.label(_marks, str(count), 13, H.ALLIANCE[alliance] if level > 0 else H.MUTED)
