class_name ELExpeditionKeywords
extends Control
## The words of an item that have a meaning of their own: they are underlined
## where an item is described, and while Alt is held the one under the pointer
## (or, elsewhere over the item, every one of its words) is explained beside it.
## On a touch screen a finger held on the word does the same.

## id: {words: [English, Russian] patterns, title, text}.
const WORDS := {
	"potency": {"words": ["[Ss]pell potency", "[Сс]ил[аыуе] заклинаний"], "title": ["Spell potency", "Сила заклинаний"],
		"text": ["Spells you cast from your hand deal and heal this much more, those with Recycling on every use, and enchantments on creatures give or take this much more. So do every kind of Hunger, gas and toxin. Creature abilities stay as they are.", "Заклинания из руки наносят и лечат на столько больше, многократные — при каждом использовании, а чары на созданиях на столько больше дают или отнимают. То же с Голодом, газами и токсинами. На способности созданий она не действует."]},
	"cast": {"words": ["Cast inscriptions?|(?<=^|\\s)Cast(?=:)", "надпис[а-яё]+, действующ[а-яё]+ при призыве и применении|При (?:призыве|применении)(?=:)"], "title": ["Cast inscription", "Надпись при призыве и применении"],
		"text": ["An effect written on a spell. It happens every time you cast that spell or summon that creature from your hand.", "Эффект, записанный на заклинании. Срабатывает каждый раз, когда вы применяете это заклинание или призываете это создание из руки."]},
	"death": {"words": ["Death inscriptions?|(?<=^|\\s)Death(?=:)", "надпис[а-яё]+, действующ[а-яё]+ при гибели|При гибели(?=:)"], "title": ["Death inscription", "Надпись при гибели"],
		"text": ["An effect written on a creature. It happens every time that creature dies.", "Эффект, записанный на создании. Срабатывает каждый раз, когда это создание погибает."]},
	"inscription": {"words": ["[Ii]nscri(?:bed|ptions?)", "[Нн]адпис[а-яё]+"], "title": ["Inscription", "Надпись"],
		"text": ["An effect added to a spell for the whole journey. Every card of that spell carries it.", "Эффект, добавленный к заклинанию на весь поход. Он есть на всех картах этого заклинания."]},
	"champion": {"words": ["[Cc]hampions?", "[Чч]емпион[а-яё]*"], "title": ["Champion", "Чемпион"],
		"text": ["One creature you choose. Every card of it arrives stronger, and it grows after elites and guardians, at camps and with the Beast Handler.", "Одно выбранное вами создание. Каждая его карта призывает его усиленным. Оно растёт после элиты и стражей, на привалах и у погонщика."]},
	"channel": {"words": ["ether channels?", "эфирн[а-яё]+ канал[а-яё]*"], "title": ["Ether channel", "Эфирный канал"],
		"text": ["Each channel gives 1 ether at the start of every turn of its hero.", "Каждый канал даёт 1 ед. эфира в начале каждого хода своего героя."]},
	"charge": {"words": ["charges?", "заряд[а-яё]*"], "title": ["Charge", "Заряд"],
		"text": ["One use in a duel. A card or an artifact without charges cannot be used again.", "Одно применение в бою. Карту или артефакт без зарядов применить нельзя."]},
	"level": {"words": ["hero levels?|[Ll]evels? higher", "[Уу]ров[а-яё]+ (?:вашего )?героя"], "title": ["Hero level", "Уровень героя"],
		"text": ["A higher level makes ether channels grow sooner, the specialization work more often and ether disturbance begin later.", "Чем выше уровень, тем раньше растут эфирные каналы, чаще срабатывает специализация и позже начинается эфирное возмущение."]},
	"active": {"words": ["active deck", "[Бб]оев[а-яё]+ колод[а-яё]+"], "title": ["Active deck", "Боевая колода"],
		"text": ["The cards drawn in duels. Cards in reserve do not count.", "Карты, которые приходят в бою. Карты в запасе не считаются."]},
	"elite": {"words": ["[Ee]lites?", "[Ээ]лит[а-яё]+"], "title": ["Elite", "Элита"],
		"text": ["A stronger opponent on the road. Victory brings a relic as well.", "Более сильный противник в пути. Победа приносит ещё и реликвию."]},
	"guardian": {"words": ["[Gg]uardians?", "[Сс]траж(?:а|у|ем|и|ей|ам|ами|ах)?(?![а-яё])"], "title": ["Guardian", "Страж"],
		"text": ["The opponent at the end of each act.", "Противник в конце каждого акта."]},
	"Trample": {"words": ["Trample", "[Кк]ровожадн[а-яё]+"], "title": ["Trample", "Кровожадный"],
		"text": ["Damage left after destroying its blockers goes to the enemy hero.", "Урон, оставшийся после гибели блокирующих, получает герой противника."]},
	"FS": {"words": ["First Strike", "Перв[а-яё]+ удар[а-яё]*"], "title": ["First Strike", "Первый удар"],
		"text": ["Strikes before its opponent, in attack and in defence.", "Бьёт раньше противника и в атаке, и в защите."]},
	"Fly": {"words": ["(?:F|f)l(?:ying|ies)", "[Лл]етают|[Лл]етающ[а-яё]+"], "title": ["Flying", "Летающий"],
		"text": ["Can be blocked only by flying creatures.", "Блокировать его могут только летающие создания."]},
	"Lifetap": {"words": ["Lifetap|[Vv]ampires?", "[Вв]ампир[а-яё]*"], "title": ["Vampire", "Вампир"],
		"text": ["Damage it deals to the enemy hero heals its owner.", "Нанося урон герою противника, лечит своего владельца на столько же."]},
	"Berserk": {"words": ["Berserk", "[Бб]ерсерк[а-яё]*"], "title": ["Berserk", "Берсерк"],
		"text": ["Must attack whenever it can.", "Атакует всегда, когда может."]},
	"NSS": {"words": ["Haste", "Готовност[а-яё]+"], "title": ["Haste", "Готовность"],
		"text": ["Can attack and use its abilities on the turn it is summoned.", "Может атаковать и применять способности в ход призыва."]},
}
## Nodes that show such words answer `words_at(global point) -> Array[String]`
## with the ids there, and are in this group.
const GROUP := "expedition_words"
const UNDERLINE := Color("d8b673")

static var _patterns := {}

## The words in `text`, in order: [first letter, length, id]. None overlap; of
## two that would, the one that begins earlier and, at the same letter, the
## longer is kept.
static func find(profile: ELProfile, text: String) -> Array:
	var tongue := int(ELRemakeText.language(profile) == "ru")
	var found := []
	for id: String in WORDS:
		var key := "%s|%d" % [id, tongue]
		if not _patterns.has(key): _patterns[key] = RegEx.create_from_string(str(WORDS[id].words[tongue]))
		for hit: RegExMatch in (_patterns[key] as RegEx).search_all(text): found.append([hit.get_start(), hit.get_end() - hit.get_start(), id])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] > b[1]))
	var result := []
	var free := 0
	for row: Array in found:
		if row[0] < free: continue
		result.append(row)
		free = row[0] + row[1]
	return result

static func title(profile: ELProfile, id: String) -> String: return ELExpeditionContent.text(profile, WORDS[id].title[0], WORDS[id].title[1])

static func meaning(profile: ELProfile, id: String) -> String:
	return ELExpeditionContent.text(profile, WORDS[id].text[0], WORDS[id].text[1])

static func hint(profile: ELProfile) -> String: return ELExpeditionContent.text(profile, "Hold Alt over an underlined word to read what it means.", "Удерживайте Alt над подчёркнутым словом, чтобы узнать, что оно значит.")

## A dotted line under a word; a full one while it is being explained.
static func underline(on: CanvasItem, at: Vector2, wide: float) -> void:
	var x := 0.0
	while x < wide:
		on.draw_rect(Rect2(at.x + x, at.y, minf(2.0, wide - x), 1.5), UNDERLINE)
		x += 4.0

## Draws the lines under `text`'s words, which `paragraph` shows from `origin`
## on. Returns [area, id] for each.
static func mark(on: CanvasItem, profile: ELProfile, text: String, paragraph: TextParagraph, origin: Vector2) -> Array:
	var result := []
	var words := find(profile, text)
	if words.is_empty(): return result
	var y := origin.y
	var shown := paragraph.get_line_count() if paragraph.max_lines_visible < 0 else mini(paragraph.max_lines_visible, paragraph.get_line_count())
	for line in shown:
		var span := paragraph.get_line_range(line)
		var tall := paragraph.get_line_size(line).y
		for word: Array in words:
			var from := maxi(word[0], span.x)
			var to := mini(word[0] + word[1], span.y)
			if from >= to: continue
			for part: Vector2 in TextServerManager.get_primary_interface().shaped_text_get_selection(paragraph.get_line_rid(line), from, to):
				underline(on, Vector2(origin.x + part.x, y + paragraph.get_line_ascent(line) + 3.0), part.y - part.x)
				result.append([Rect2(origin.x + part.x, y, part.y - part.x, tall), word[2]])
		y += tall + paragraph.line_spacing
	return result

## Of `areas`, the word at `point`; anywhere else over the item, all of them.
static func pick(areas: Array, point: Vector2) -> Array[String]:
	var all: Array[String] = []
	for row: Array in areas:
		if (row[0] as Rect2).grow(3.0).has_point(point): return [row[1]]
		if row[1] not in all: all.append(row[1])
	return all

## A line of text with its words underlined.
class Words extends Label:
	var profile: ELProfile
	var _areas: Array = []

	func _ready() -> void: add_to_group(GROUP)

	func _draw() -> void:
		_areas.clear()
		for word: Array in ELExpeditionKeywords.find(profile, text):
			var run := Rect2()
			for index in range(word[0], word[0] + word[1] + 1):
				var letter := get_character_bounds(index) if index < word[0] + word[1] else Rect2()
				if run.has_area() and letter.has_area() and absf(letter.position.y - run.position.y) < 2.0:
					run = run.merge(letter)
					continue
				if run.has_area():
					_areas.append([run, word[2]])
					ELExpeditionKeywords.underline(self, Vector2(run.position.x, run.end.y - 2.0), run.size.x)
				run = letter

	func words_at(at: Vector2) -> Array[String]:
		return ELExpeditionKeywords.pick(_areas, get_global_transform().affine_inverse() * at)

# --- The explanation ----------------------------------------------------------

var profile: ELProfile
var _shown: Array[String] = []
var _panel: PanelContainer
var _held := 0.0
## Set by checks and captures, in place of a held key and the pointer.
var forced := Vector2.INF

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 60

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", ELExpeditionLook.plate(Color("14110cfa"), ELExpeditionLook.GOLD, 12.0, 1, 5))
	_panel.visible = false
	add_child(_panel)

func _process(delta: float) -> void:
	# A tap is no question, a finger that stays is.
	_held = _held + delta if DisplayServer.is_touchscreen_available() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0
	var asked := forced != Vector2.INF or Input.is_key_pressed(KEY_ALT) or _held > 0.35
	if not asked or not is_visible_in_tree():
		if _panel.visible: _tell([])
		return
	var at := forced if forced != Vector2.INF else get_global_mouse_position()
	var ids: Array[String] = []
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var item := node as Control
		if item == null or not item.is_visible_in_tree() or not item.get_global_rect().has_point(at) or not _uncovered(item, at): continue
		ids = item.words_at(at)
		if not ids.is_empty(): break
	if ids != _shown: _tell(ids)
	if _panel.visible: _place(at)

## Not scrolled out of sight.
func _uncovered(item: Control, at: Vector2) -> bool:
	var above := item.get_parent()
	while above is Control:
		if (above as Control).clip_contents and not (above as Control).get_global_rect().has_point(at): return false
		above = above.get_parent()
	return true

func _tell(ids: Array[String]) -> void:
	_shown = ids
	for child: Node in _panel.get_children():
		_panel.remove_child(child)
		child.queue_free()
	_panel.visible = not ids.is_empty()
	if ids.is_empty(): return
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = 320
	rows.add_theme_constant_override("separation", 4)
	_panel.add_child(rows)
	for id: String in ids:
		rows.add_child(ELExpeditionLook.heading(title(profile, id), 16))
		rows.add_child(ELExpeditionLook.label(meaning(profile, id), 14))
	_panel.reset_size()

func _place(at: Vector2) -> void:
	var local := get_global_transform().affine_inverse() * at
	_panel.reset_size()
	var place := local + Vector2(18, 20)
	if place.x + _panel.size.x > size.x - 8.0: place.x = local.x - _panel.size.x - 14.0
	if place.y + _panel.size.y > size.y - 8.0: place.y = local.y - _panel.size.y - 14.0
	_panel.position = place.clamp(Vector2(8, 8), (size - _panel.size - Vector2(8, 8)).max(Vector2(8, 8)))
