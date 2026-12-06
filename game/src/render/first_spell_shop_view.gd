class_name ELFirstSpellShopView
extends ELHeroScreenView
## First-game laboratory screen (Controls "SpellShop") composed from the
## original CutParts (1024 set) at the registry ShiftX/ShiftY. The left half is
## the hero panel shared with the HeroScreen; its spellbook shows the shop's
## draft. The right half lists the shop's spells (2 x 8 cells, SShopUp/Down)
## and a price table: the resource column, the selected spell's price for the
## selected book slot, and the total bill or, with ComponentPrice, the rune
## price of the selected spell.
##
## As in the second game's shop, a shop spell is picked up with a click and
## put on a book slot with a second click or dragged onto it (the right
## button, or a drop away from the book, lets it go); a
## right click on a shop spell buys it into the selected slot, one on a bought
## slot gives it back. A book click alone selects the slot to replace, a
## double click on a shop spell buys it. Each purchase moves the selection on
## to the next slot. BuySpell stages the replacement, RetrieveSpell undoes the
## selected slot, AcceptBuy pays and closes, DeclineBuy or Escape closes
## without buying. ELFirstSpellShop keeps the pricing and draft rules.
## A preview trade (#373, from the Remote Use prompt) shows the same screen
## with its stock and prices, and every purchase control stays disabled.
const PANEL := "SpellShop"
const SHOP_CELL := Vector2(516, 107)
const SHOP_COLUMNS := 2
const SHOP_ROWS := 8
const PRICE_COLUMNS := [400.0, 452.0]
const PRICE_TOP := 162.0
const PRICE_STEP := 35.0
const PRICE_BOX := Vector2(30, 18)
const RED := Color(1, 0, 0)
const WHITE := Color(1, 1, 1)
const PICK := Color("e8e0cc")
const TIPS := {"SpellTt1": Rect2(346, 132, 26, 24), "SpellTt2": Rect2(397, 132, 30, 24), "SpellTt3": Rect2(450, 134, 30, 22), "SpellTt4": Rect2(447, 135, 30, 23)}

var trade: ELFirstSpellShop
## Selected book slot and shop spell; `pick` is -1 when the shop has no spells.
var slot := 0
var pick := 0
## ComponentPrice: false shows the total bill, true the selected spell's rune price.
var rune_price := false
var shop_scroll := 0
## The shop spell carried on the cursor ("" for none) and where it is drawn.
var carry := ""
var carry_at := Vector2.ZERO
var _type_pieces := {"Type1": [], "Type2": []}

func build_shop(owner: ELAdventureDirector, panel: ELAdventureHud, exchange_trade: ELFirstSpellShop) -> void:
	director = owner
	state = owner.state
	hud = panel
	profile = state.map.profile
	trade = exchange_trade
	shop_book_order = range(trade.pending.size())
	heroes = [trade.hero_id]
	# The HeroScreen's own right-hand parts (global spells, level-up) are absent.
	exchange = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sheet = Sheet.new()
	sheet.view = self
	sheet.size = Vector2(660, 600)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sheet)
	_compose()
	_build_side(0)
	_header(Rect2(53, 0, 220, 23), "CtrlSpellHeroCaption", 20)
	# The original sets the shop caption to the laboratory's name on opening.
	_header(Rect2(373, 0, 220, 23), "", 20, ELBuildingScreen.title(profile, state.object(trade.shop_id)))
	_header(Rect2(342, 41, 278, 18), "CtrlSpellShopText1", 17)
	_header(Rect2(342, 59, 278, 18), "CtrlSpellShopText2", 17)
	_button("BuySpell", Vector2.ZERO).pressed.connect(buy)
	_button("RetrieveSpell", Vector2.ZERO).pressed.connect(retrieve)
	_button("AcceptBuy", Vector2.ZERO).pressed.connect(accept)
	_button("DeclineBuy", Vector2.ZERO).pressed.connect(cancel_trade)
	_button("SShopUp", Vector2.ZERO).pressed.connect(func(): scroll_shop(-1))
	_button("SShopDown", Vector2.ZERO).pressed.connect(func(): scroll_shop(1))
	_button("ComponentPrice", Vector2.ZERO).pressed.connect(func(): rune_price = not rune_price; refresh())
	slot = 0
	pick = 0 if not trade.stock.is_empty() else -1
	_build_online_message()
	resized.connect(_layout)
	_layout()
	refresh()

## Panel art in registry order, "Last" pieces on top; the third price
## column's header has a Type1 (bill) and a Type2 (rune price) variant.
func _compose() -> void:
	var parts := panel_parts(hud, profile)
	_pieces.assign(parts.pieces)
	_type_pieces = {"Type1": parts.Type1, "Type2": parts.Type2}

## The SpellShop panel art: {"pieces", "Type1", "Type2"} (the book screen
## draws on the same panel).
static func panel_parts(hud: ELAdventureHud, profile: ELProfile) -> Dictionary:
	var _pieces: Array[Dictionary] = []
	var _type_pieces := {"Type1": [], "Type2": []}
	var table := profile.table("CutParts")
	var keys: Array = table.keys()
	keys.sort_custom(func(a: Variant, b: Variant): return int(a) < int(b))
	# Generic pieces first, then the 1024 set, then "Last": this order closes
	# the frame (the 1024 border pieces lie over the generic panel corners).
	var generic: Array[Dictionary] = []
	var last: Array[Dictionary] = []
	for key: Variant in keys:
		var row: Dictionary = table[key]
		if str(row.get("Ctrl", "")) != PANEL: continue
		var masks: Variant = row.get("Msk", [])
		if not masks is Array: masks = [masks]
		if masks.has("Res1"): continue
		var piece := hud.cut(row)
		if piece.is_empty(): continue
		if masks.has("Type1") or masks.has("Type2"): _type_pieces["Type1" if masks.has("Type1") else "Type2"].append(piece)
		elif masks.has("Last"): last.append(piece)
		elif not masks.has("Res2"): generic.append(piece)
		else: _pieces.append(piece)
	generic.append_array(_pieces)
	generic.append_array(last)
	return {"pieces": generic, "Type1": _type_pieces.Type1, "Type2": _type_pieces.Type2}

## Header text, reduced until it fits its original box.
func _header(rect: Rect2, key: String, size: int, text := "") -> Label:
	if text.is_empty(): text = profile.text(key)
	while size > 11 and hud._bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x: size -= 1
	return _label(rect, text, size, CAPTION, hud._bold)

## The ComponentPrice art follows the mode (Type1 bill, Type2 rune price).
func _price_button() -> void:
	var button: ELAdventureHud.CutButton = buttons.ComponentPrice
	var type := "Type2" if rune_price else "Type1"
	var free := hud.rows("ComponentPrice", [type, "Free"])
	var push := hud.rows("ComponentPrice", [type, "Push"])
	var light := hud.rows("ComponentPrice", ["Light", "Free"])
	button.parts = {"normal": hud.cut(free[0]) if not free.is_empty() else {}, "pressed": hud.cut(push[0]) if not push.is_empty() else {},
		"hover": hud.cut(light[0]) if not light.is_empty() else {}, "hover_pressed": {}}
	button.place(Vector2.ZERO)
	var tip := profile.text("CtrlTtComponentPrice")
	if tip != "CtrlTtComponentPrice": button.tooltip_text = tip

func book_cards(_side: int) -> Array:
	return ELSpellInventory.in_slot_order(trade.cards, shop_book_order)

func book_uses(_side: int) -> Array:
	return ELSpellInventory.in_slot_order(trade.uses, shop_book_order)

func book_under(_side: int) -> Array[String]:
	return ELSpellInventory.in_slot_order(trade.unders, shop_book_order)

func shop_rect(index: int) -> Rect2:
	var visible := index - shop_scroll * SHOP_COLUMNS
	return Rect2(SHOP_CELL + Vector2(STEP * (visible % SHOP_COLUMNS), 52 * (visible / SHOP_COLUMNS)), ICON)

func book_rect(index: int) -> Rect2:
	return Rect2(Vector2(29 + 53 * (index % 5), 389 + 52 * (index / 5)), ICON)

func max_scroll() -> int:
	return maxi(0, ceili(trade.stock.size() / float(SHOP_COLUMNS)) - SHOP_ROWS)

func scroll_shop(delta: int) -> void:
	shop_scroll = clampi(shop_scroll + delta, 0, max_scroll())
	refresh()

func shop_at(point: Vector2) -> int:
	for index in range(shop_scroll * SHOP_COLUMNS, mini(trade.stock.size(), (shop_scroll + SHOP_ROWS) * SHOP_COLUMNS)):
		if shop_rect(index).has_point(point): return index
	return -1

func book_at(point: Vector2) -> int:
	for index in mini(15, trade.cards.size()):
		if book_rect(index).has_point(point): return int(shop_book_order[index])
	return -1

func press(point: Vector2) -> void:
	carry_at = point
	var book := book_at(point)
	if book >= 0:
		slot = book
		if not _purchase_pending and not trade.preview:
			held = {"kind": "book", "index": book, "icon": profile.card_icon(trade.cards[book])}
		refresh()
		return
	var index := shop_at(point)
	if index < 0:
		carry = ""
		refresh()
		return
	pick = index
	if double_click:
		carry = ""
		buy()
		return
	carry = trade.stock[index] if not _purchase_pending and not trade.preview else ""
	# The carried spell may also be dragged onto a book slot (drawn as carried).
	if not carry.is_empty(): held = {"kind": "shop", "index": index}
	refresh()

func release(point: Vector2) -> void:
	if held.get("kind") == "book" and not dragging and point.distance_to(press_at) <= DRAG_SLOP and not carry.is_empty():
		var card := carry
		carry = ""
		_stage(int(held.index), card)
		refresh()
	super.release(point)

## A shop spell dragged onto a book slot is staged there as with the second
## click; released anywhere else it is let go.
func drop_held(item: Dictionary, point: Vector2) -> void:
	var book := book_at(point)
	if item.kind == "book":
		carry = ""
		if not _purchase_pending and ELSpellInventory.swap_slots(shop_book_order, shop_book_order.find(item.index), shop_book_order.find(book)):
			slot = int(item.index)
		refresh()
		return
	if item.kind != "shop" or carry.is_empty(): return
	var card := carry
	carry = ""
	if book >= 0:
		slot = book
		_stage(book, card)
	refresh()

## Right button: lets a carried spell go, gives back a bought slot, or buys
## the shop spell under the cursor into the selected slot.
func right_press(point: Vector2) -> bool:
	if not carry.is_empty():
		carry = ""
		refresh()
		return true
	var book := book_at(point)
	if book >= 0:
		slot = book
		retrieve()
		return true
	var index := shop_at(point)
	# The hero panel: a skill (#421), the specialisation plate (#351) or an item holds its tooltip up.
	if index < 0: return super.right_press(point)
	pick = index
	buy()
	return true

func pointer(point: Vector2) -> void:
	carry_at = point
	if not carry.is_empty(): sheet.queue_redraw()

func wheel(point: Vector2, direction: int) -> bool:
	if not Rect2(SHOP_CELL, Vector2(STEP * SHOP_COLUMNS, 52 * SHOP_ROWS)).has_point(point): return false
	scroll_shop(direction)
	return true

func selected_card() -> String:
	return trade.stock[pick] if pick >= 0 and pick < trade.stock.size() else ""

func buy() -> void:
	if _purchase_pending: return
	var card := selected_card()
	if card.is_empty() or slot < 0 or slot >= trade.cards.size(): return
	_stage(slot, card)
	refresh()

## Stages `card` into book slot `at`; the selection moves on to the next slot
## so several copies are bought with repeated clicks.
func _stage(at: int, card: String) -> void:
	if _purchase_pending or not trade.replace(at, card): return
	if trade.cards.size() > 1: slot = int(shop_book_order[(shop_book_order.find(at) + 1) % trade.cards.size()])

func retrieve() -> void:
	if _purchase_pending: return
	if slot < 0 or slot >= trade.pending.size() or trade.pending[slot].is_empty(): return
	trade.clear(slot)
	refresh()

func accept() -> void:
	if _purchase_pending: return
	if strategic_session != null:
		if not shop_order_changed() and not trade.pending.any(func(card: String): return not card.is_empty()):
			cancel_trade()
			return
		var action := "visit_buy_spells" if strategic_shop_visit else "buy_spells"
		var order := [action, trade.hero_id, trade.shop_id] + trade.pending
		if shop_order_changed(): order.append(shop_order_for_network())
		if trade.problem().is_empty(): _manage_online(order, true)
		return
	if not trade.commit(shop_book_order):
		refresh()
		return
	closed.emit()

func cancel_trade() -> void:
	if _purchase_pending or _no_way_back(): return
	if strategic_shop_visit: _manage_online(["visit_close", trade.hero_id, trade.shop_id], true)
	elif trade.cancel(): closed.emit()

## Escape closes the screen without buying.
func cancel() -> void:
	cancel_trade()

## The last step's free exchange before the White Lords: the original greys
## out the cross, and the check mark (with or without changes) is the only
## way on to the battles (#412).
func _no_way_back() -> bool:
	return trade.free_exchange() and not trade.preview and strategic_session == null

func wallet() -> Dictionary:
	return state.players[state.object(trade.hero_id).owner].resources

## The selected spell's price for the selected slot, or {} when it shows "-"
## (no spells, or the slot already holds that spell).
func spell_price() -> Dictionary:
	var card := selected_card()
	if card.is_empty() or slot < 0 or slot >= trade.cards.size() or trade.cards[slot] == card: return {}
	return trade.quote(card, slot)

## The third column: the bill, or the selected spell's rune (Charge) price.
func third_column() -> Dictionary:
	if selected_card().is_empty(): return {}
	if not rune_price: return trade.bill()
	var row: Dictionary = profile.table("CombatSpells").get(selected_card(), {})
	var result := ELResources.empty("el1")
	for kind: String in result: result[kind] = int(row.get("Charge" + kind, 0))
	return result

## Red marks: a price above the stock left after the bill, a bill above the stock.
func price_red(column: int, kind: String) -> bool:
	var money := int(wallet().get(kind, 0))
	if column == 0:
		var price := spell_price()
		return not price.is_empty() and int(price[kind]) > money - int(trade.bill()[kind])
	return not rune_price and not selected_card().is_empty() and int(trade.bill()[kind]) > money

func refresh() -> void:
	_refresh_sides()
	shop_scroll = clampi(shop_scroll, 0, max_scroll())
	slot = clampi(slot, 0, maxi(0, trade.cards.size() - 1))
	if pick >= trade.stock.size(): pick = trade.stock.size() - 1
	var stocked := not trade.stock.is_empty()
	for name: String in ["BuySpell", "RetrieveSpell", "AcceptBuy", "ComponentPrice"]: buttons[name].visible = stocked
	buttons.RetrieveSpell.disabled = slot >= trade.pending.size() or trade.pending[slot].is_empty()
	buttons.AcceptBuy.disabled = not trade.problem().is_empty()
	buttons.BuySpell.disabled = _purchase_pending or trade.preview
	buttons.DeclineBuy.disabled = _purchase_pending or _no_way_back()
	if _purchase_pending:
		buttons.RetrieveSpell.disabled = true
		buttons.AcceptBuy.disabled = true
	buttons.SShopUp.disabled = shop_scroll <= 0
	buttons.SShopDown.disabled = shop_scroll >= max_scroll()
	_price_button()
	sheet.queue_redraw()

func _draw_sheet() -> void:
	super._draw_sheet()
	for piece: Dictionary in _type_pieces["Type2" if rune_price else "Type1"]: sheet.draw_texture_rect_region(piece.texture, piece.rect, piece.source)
	if slot >= 0 and slot < mini(15, trade.cards.size()): sheet.draw_rect(book_rect(shop_book_order.find(slot)).grow(1), PICK, false, 2.0)
	for index in range(shop_scroll * SHOP_COLUMNS, (shop_scroll + SHOP_ROWS) * SHOP_COLUMNS):
		var rect := shop_rect(index)
		if index >= trade.stock.size():
			ELFirstSpellCells.draw_empty(sheet, profile, rect)
			continue
		ELFirstSpellCells.draw_spell(sheet, profile, trade.stock[index], rect)
		if index == pick: sheet.draw_rect(rect.grow(1), PICK, false, 2.0)
	var font: Font = hud._bold
	var kinds := ELResources.types("el1")
	var columns := [spell_price(), third_column()]
	for column in 2:
		var values: Dictionary = columns[column]
		for row in kinds.size():
			var text := "-" if values.is_empty() else str(int(values[kinds[row]]))
			var box := Rect2(Vector2(PRICE_COLUMNS[column], PRICE_TOP + PRICE_STEP * row), PRICE_BOX)
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var at := Vector2(box.get_center().x - width * 0.5, box.position.y + 14)
			sheet.draw_string(font, at + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.9))
			sheet.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, price_ink(values, kinds[row], not values.is_empty() and price_red(column, kinds[row])))
	# Bought slots carry a gold frame; the carried spell follows the cursor.
	for index in mini(15, trade.pending.size()):
		if not trade.pending[index].is_empty(): sheet.draw_rect(book_rect(shop_book_order.find(index)).grow(-1), Color(0.95, 0.8, 0.35, 0.8), false, 1.5)
	if not carry.is_empty() and not (dragging and held.get("kind") == "book"):
		var rect := Rect2(carry_at - ICON * 0.5, ICON)
		sheet.draw_texture_rect(profile.card_icon(carry), rect, false, Color(1, 1, 1, 0.85))
		sheet.draw_rect(rect, PICK, false, 1.5)

func tooltip_at(point: Vector2) -> String:
	var resource := resource_tip(point, Vector2(350, PRICE_TOP - 4), PRICE_STEP)
	if not resource.is_empty(): return resource
	var index := shop_at(point)
	if index >= 0:
		var card: String = trade.stock[index]
		# Type, name, ether cost and description as the original shows them,
		# then the price in resources (player report #125).
		return ELCombatTooltip.spell_text(profile, card) + "\n" + ELResources.price_tooltip(profile, trade.quote(card, slot)) \
			+ "\n\n" + ELRemakeText.t("Click to pick it up, then click a book slot. Right click: buy into the selected slot.", profile)
	var book := book_at(point)
	if book >= 0 and book < trade.pending.size() and not trade.pending[book].is_empty():
		return super.tooltip_at(point) + "\n" + ELRemakeText.t("Right click: give this purchase back.", profile)
	for name: String in TIPS:
		if name == ("SpellTt3" if rune_price else "SpellTt4"): continue
		if TIPS[name].has_point(point): return profile.text("CtrlTt" + name)
	return super.tooltip_at(point)
