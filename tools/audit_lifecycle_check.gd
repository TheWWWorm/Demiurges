extends SceneTree
## Focused regression cases for the accepted lifecycle audit fixes, plus
## controls preserving the original-game conflicts that were deferred.
## godot --headless --path game --script ../tools/audit_lifecycle_check.gd
const Fixtures := preload("res://../tools/duel_fixtures.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		push_error(label)

func board(p: ELProfile, hand: Array = [], army: Array = [], spec := "NONE") -> ELDuel:
	var d := Fixtures.build(p, {"rng": 212, "heroes": [
		{"health": 20, "maximum": 20, "mana": 200, "channels": 3, "hand": hand, "grave": [], "skills": {}, "spec": spec, "level": 20, "spec_level": 20, "luck": 0, "suppression": 0},
		{"health": 20, "maximum": 20, "mana": 200, "channels": 3, "hand": [], "grave": [], "skills": {}, "spec": "NONE", "luck": 0, "suppression": 0}], "creatures": army})
	d.setup.specs = true
	return d

func cast(d: ELDuel, card: String, target := -1, choice := -1, amount := 0) -> bool:
	var index: int = d.heroes[d.active_side()].hand.find(card)
	var ok := index >= 0 and d.cast(index, target, choice, amount)
	check(ok, d.profile.id + " cast " + card + ": " + d.error)
	return ok

func effect(d: ELDuel, target: int, card: String) -> int:
	for e: Dictionary in d.entity(target).get("enchantments", []):
		if e.card == card: return int(e.id)
	return -1

func run() -> void:
	for edition: String in ["el1", "el2"]:
		var p := ELProfile.new()
		check(p.mount(edition, "C:/Program Files (x86)/Steam/steamapps/common/" + ("Etherlords" if edition == "el1" else "Etherlords II")), "mount " + edition)
		quick_fix(p)
		horrors(p)
		queens(p)
		mass_dispel(p)
		water_link(p)
		mother_bee(p)
		blessing(p)
		listener_save(p)
		hunger_save(p)
		retained_target_stats(p)
		if edition == "el1":
			eternal(p)
			fatal_disease_control(p)
		else:
			death_order(p)
			parasites(p)
			pale_dispel_control(p)
	check(checks >= 200, "all lifecycle cases executed")
	print(JSON.stringify({"suite": "audit_lifecycle", "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func quick_fix(p: ELProfile) -> void:
	for route: String in ["UNSM", "CLNP"]:
		var d := board(p, ["QKFX"] + (["LFGR"] if p.id == "el2" else []) + [route])
		d.heroes[0].grave = ["TIWR"]
		cast(d, "QKFX", 0, 0)
		if p.id == "el2": cast(d, "LFGR", 2)
		cast(d, route, 2, effect(d, 2, "QKFX") if route == "CLNP" else -1)
		if route == "UNSM":
			check(d.heroes[0].hand == ["TIWR"], p.id + " DUEL001 deferred return wording")
		else:
			check(not d.creatures.has(2), p.id + " DUEL008 QKFX removal")

func horrors(p: ELProfile) -> void:
	var d := board(p, ["WKHR", "WTLK", "RIFT"])
	cast(d, "WKHR")
	cast(d, "WTLK", 2)
	cast(d, "RIFT", 2)
	check(d.creatures.size() == 1 and d.creatures.values()[0].card == "WKHR" and d.creatures.values()[0].damage == 3, p.id + " WKHR wave follows revival")
	for card: String in ["UNSM", "GRUN"]:
		d = board(p, ["WKHR", card], [{"card": "GBAT", "owner": 1}])
		cast(d, "WKHR")
		cast(d, card, 3 if card == "UNSM" else -1)
		check(d.creatures.is_empty() and d.heroes[1].grave.has("GBAT"), p.id + " WKHR leave wave " + card)

func queens(p: ELProfile) -> void:
	var cases: Array = [["TIQN", "TIWR"], ["BEQN", "BEWR"], ["GRFG", "GIFG"]]
	if p.id == "el1": cases.append(["TIWK", "TIWR"])
	for pair: Array in cases:
		for linked: bool in [false, true]:
			var hand: Array = [pair[0]] + (["WTLK"] if linked else []) + ["RIFT"]
			var d := board(p, hand, [{"card": pair[1], "owner": 0}])
			var damage := int(d.creatures[2].toughness)
			cast(d, pair[0])
			if linked: cast(d, "WTLK", 3)
			d.creatures[2].damage = damage
			cast(d, "RIFT", 3)
			check(d.creatures.has(2) == (linked and pair[0] in ["TIQN", "BEQN"]), p.id + " aura revival " + pair[0] + " linked=" + str(linked))

func mass_dispel(p: ELProfile) -> void:
	for spell: String in ["CLSN", "DECN"]:
		for reversed_order: bool in [false, true]:
			var cards: Array = ["ENWO", "WEAK"] if reversed_order else ["WEAK", "ENWO"]
			var d := board(p, cards + ["ZAPP", spell], [{"card": "GBAT", "owner": 0}])
			for card: String in cards: cast(d, card, 2 if card == "WEAK" else -1)
			cast(d, "ZAPP", 2)
			cast(d, spell)
			check(d.creatures.has(2) and d.creatures[2].power == 5 and d.creatures[2].toughness == 4 and d.creatures[2].damage == 1, p.id + " mass dispel " + spell + " reverse=" + str(reversed_order))

func water_link(p: ELProfile) -> void:
	for modifier: String in ["STAT", "SHSK", "ENWO", "DRGS"]:
		for mastery: bool in [false, true]:
			var d := board(p, [modifier, "WTLK", "RIFT"], [{"card": "TIWR", "owner": 0}], "UWLS" if mastery else "NONE")
			cast(d, modifier, 2 if modifier in ["STAT", "SHSK"] else -1)
			cast(d, "WTLK", 2)
			# Both games heal by the linked creature's base pair, whatever enchants it.
			var row: Dictionary = p.table("CombatCreatures").TIWR
			d.rng_state = 212
			cast(d, "RIFT", 2)
			var want := 20 + int(row.Toughness) + (int(row.Power) if mastery else 0)
			check(d.heroes[0].health == want, p.id + " WTLK " + modifier + " mastery=" + str(mastery))
	var d := board(p, ["WTLK", "SHSK", "RIFT"], [{"card": "TIWR", "owner": 0}])
	cast(d, "WTLK", 2)
	cast(d, "SHSK", 2)
	cast(d, "RIFT", 2)
	check(d.heroes[0].health == 20 + int(p.table("CombatCreatures").TIWR.Toughness), p.id + " WTLK is independent of modifier cast order")

func eternal(p: ELProfile) -> void:
	for route: String in ["RIFT", "UNSM", "PRFY", "ETTD"]:
		var d := board(p, ["TGSK", "SHSK", route], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 0}], "ETEN")
		cast(d, "TGSK", 2)
		cast(d, "SHSK", 2)
		d.rng_state = 212
		cast(d, route, 3 if route == "ETTD" else 2, effect(d, 2, "TGSK") if route in ["PRFY", "ETTD"] else -1)
		if route == "RIFT": check(d.heroes[0].hand.has("TGSK") and d.heroes[0].hand.has("SHSK"), "BLUE008 death returns both")
		elif route == "UNSM": check(d.heroes[0].hand == ["TIWR"], "BLUE008 unsummon control")
		else: check(d.heroes[0].hand.has("TGSK"), "DUEL006 ETEN " + route)
	var d := board(p, ["TGSK", "ETTD"], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 0}], "MSEN")
	cast(d, "TGSK", 2)
	d.rng_state = 212
	cast(d, "ETTD", 3, effect(d, 2, "TGSK"))
	check(effect(d, 2, "TGSK") >= 0, "DUEL006 Sentinel survives sacrifice dispel")
	d = board(p, ["TGSK", "PRFY"], [{"card": "TIWR", "owner": 0}], "ETEN")
	cast(d, "TGSK", 2)
	d.creatures[2].damage = 2
	d.rng_state = 212
	cast(d, "PRFY", 2, effect(d, 2, "TGSK"))
	var returned := -1
	var died := -1
	for i in d.history.size():
		if d.history[i].kind == "return_card": returned = i
		if d.history[i].kind == "death": died = i
	check(returned >= 0 and died > returned, "BLUE008 returns before lethal detach")
	d = board(p, ["BLSS"], [{"card": "TIWR", "owner": 0}], "ETEN")
	cast(d, "BLSS", 2)
	d.attacker = 1
	d.rng_state = 212
	d._turn_enchantments(false)
	check(d.heroes[0].hand.is_empty() and d.rng_state == 212, "BLUE008 natural expiry does not return or roll ETEN")

func death_order(p: ELProfile) -> void:
	for bat_first: bool in [false, true]:
		var hand: Array = ["BATT", "BASO", "CLIG"] if bat_first else ["BASO", "BATT", "CLIG"]
		var d := board(p, hand)
		d._give_card(1, "WEAK")
		for card: String in hand.slice(0, 2): cast(d, card)
		d.heroes[0].deck = ["STRT"]
		d.heroes[0].spell_uses = [1]
		d.heroes[1].deck = []
		d.heroes[1].spell_uses = []
		d.setup.puzzle_fixed_hands = false
		cast(d, "CLIG", 2)
		check(d.heroes[0].hand == (["STRT"] if bat_first else []), "BATT/BASO/WEAK creation order bat_first=" + str(bat_first))

func parasites(p: ELProfile) -> void:
	for parasite_first: bool in [false, true]:
		var d := board(p, ["ENVM", "LFGR"])
		if parasite_first: d._summon(0, "IRMZ")
		cast(d, "ENVM", 0)
		if not parasite_first: d._summon(0, "IRMZ")
		cast(d, "LFGR", 0)
		check(d.end_phase(), "parasite end")
		check(d.heroes[0].health == (18 if parasite_first else 16), "parasite creation order " + str(parasite_first))

func mother_bee(p: ELProfile) -> void:
	var d := board(p, ["TWST", "BEWR"], [{"card": "MOBE", "owner": 0}, {"card": "TIWR", "owner": 0}, {"card": "BEWR", "owner": 1}])
	cast(d, "TWST", 2)
	cast(d, "BEWR")
	check(d.has_flag(5, "Berserk") and not d.has_flag(3, "Berserk") and not d.has_flag(4, "Berserk"), p.id + " Mother future Bee and owner/race controls")
	d._give_card(1, "CHCM")
	d.attacker = 1
	cast(d, "CHCM", 5)
	check(d.has_flag(5, "Berserk"), p.id + " Mother granted frenzy stays after Bee changes controller")
	d.attacker = 0
	var restored := ELDuel.new()
	check(restored.restore(p, {"format": "etherlords-duel", "version": 1, "state": d.snapshot()}), p.id + " Mother aura save restore " + restored.error)
	if not restored.creatures.is_empty():
		restored._summon(0, "BEWR")
		check(restored.has_flag(restored.next_id - 1, "Berserk"), p.id + " Mother aura survives save")
		restored._turn_enchantments(false)
		check(not restored.has_flag(restored.next_id - 1, "Berserk"), p.id + " Mother aura expires on owner turn")
		restored._summon(0, "BEWR")
		check(not restored.has_flag(restored.next_id - 1, "Berserk"), p.id + " Mother later arrivals after expiry stay normal")
	d = board(p, ["ENWO", "WEAK", "SFGS"], [{"card": "MOBE", "owner": 0}, {"card": "BEWR", "owner": 0}])
	cast(d, "ENWO")
	cast(d, "WEAK", 2)
	cast(d, "SFGS")
	d.heroes[0].mana = 0
	check(d.end_phase(), "Mother gas end")
	check(not d.creatures.has(2) and d.has_flag(3, "Berserk"), p.id + " Mother same-end expiry deferred")

func blessing(p: ELProfile) -> void:
	var d := board(p, [], [{"card": "TIWR", "owner": 0}])
	d._enchant("WNBL", 0, 2, {"power": 4, "toughness": 4, "price": 0})
	check(d.creatures[2].power == 6 and d.creatures[2].toughness == 6 and d.dispellable(2, d.creatures[2].enchantments[0]), p.id + " WNBL ordinary enchantment")
	d._turn_enchantments(false)
	check(effect(d, 2, "WNBL") >= 0, p.id + " WNBL keeps own turn")
	d.attacker = 1
	d._turn_enchantments(false)
	check(effect(d, 2, "WNBL") < 0 and d.creatures[2].power == 2, p.id + " WNBL opposing turn expiry")
	d = board(p, [], [{"card": "TIWR", "owner": 0}], "GBLP")
	d._enchant("BLSS", 0, 2, {"power": 3, "toughness": 3})
	d.attacker = 1
	d.rng_state = 212
	d._turn_enchantments(false)
	check(effect(d, 2, "BLSS") >= 0, p.id + " DUEL005 existing Bless preservation remains")
	d = board(p, [], [{"card": "TIWR", "owner": 0}], "GBLP")
	d.heroes[0].spec_level = 4
	d._enchant("WNBL", 0, 2, {"power": 4, "toughness": 4, "price": 0})
	d.attacker = 1
	if p.id == "el2":
		d.plane_change(2, true)
		check(d.creatures[2].power == 2, "WNBL dormant in Plane")
	d.rng_state = 1
	d._turn_enchantments(false)
	check(effect(d, 2, "WNBL") >= 0, p.id + " DUEL005 caster mastery preserves Scroll")
	d.rng_state = 10000
	d._turn_enchantments(false)
	check(effect(d, 2, "WNBL") < 0, p.id + " DUEL005 failed caster roll expires Scroll")

func listener_save(p: ELProfile) -> void:
	var d := board(p, ["BASO"])
	d._summon(0, "BATT")
	cast(d, "BASO")
	var saved := d.snapshot()
	var restored := ELDuel.new()
	check(restored.restore(p, {"format": "etherlords-duel", "version": 1, "state": saved}), p.id + " listener order save restore")
	check(int(restored.creatures[2].listener_order) < int(restored.heroes[0].enchantments[0].id), p.id + " listener interleaving retained")
	var bad := saved.duplicate(true)
	bad.creatures[2].listener_order = int(bad.heroes[0].enchantments[0].id)
	check(not ELDuel.new().restore(p, {"format": "etherlords-duel", "version": 1, "state": bad}), p.id + " duplicate callback order rejected")
	var legacy := saved.duplicate(true)
	legacy.creatures[2].erase("listener_order")
	check(ELDuel.new().restore(p, {"format": "etherlords-duel", "version": 1, "state": legacy}), p.id + " legacy callback order fallback")

func fatal_disease_control(p: ELProfile) -> void:
	var d := board(p, ["FTDS", "CHCM"], [{"card": "TNSA", "owner": 1}])
	cast(d, "FTDS")
	cast(d, "CHCM", 2)
	check(d.creatures[2].owner == 0 and not d.recovery_blocked(0), "FTDS-CONTROL dynamic ownership deferred")

func hunger_save(p: ELProfile) -> void:
	var d := board(p, ["SHSK", "SLRP", "HUNG", "RIFT"], [{"card": "STRT", "owner": 1}], "UHGW")
	cast(d, "SHSK", 2)
	cast(d, "SLRP", 2)
	d.rng_state = 212
	cast(d, "HUNG", 2)
	check(d.has_flag(2, "NoRegen"), p.id + " Hunger save setup")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(d.snapshot()))
	var restored := ELDuel.new()
	var restored_ok := restored.restore(p, {"format": "etherlords-duel", "version": 1, "state": saved})
	check(restored_ok, p.id + " Hunger JSON save restore: " + restored.error)
	if not restored_ok: return
	check(restored.has_flag(2, "NoRegen") and restored.creatures[2].temporary[0].id == d.creatures[2].temporary[0].id, p.id + " Hunger status and callback ID retained")
	cast(restored, "RIFT", 2)
	check(not restored.creatures.has(2) and restored.heroes[1].mana == 200, p.id + " restored Hunger blocks later Self Repair")
	var expiring := ELDuel.new()
	check(expiring.restore(p, {"format": "etherlords-duel", "version": 1, "state": saved}), p.id + " Hunger expiry restore")
	check(expiring.end_phase() and not expiring.has_flag(2, "NoRegen"), p.id + " restored Hunger expires on opposing turn")
	var invalid := saved.duplicate(true)
	invalid.creatures["2"].temporary[0].flags = ["NoRegen", "FS"]
	check(not ELDuel.new().restore(p, {"format": "etherlords-duel", "version": 1, "state": invalid}), p.id + " malformed Hunger flags rejected")

func retained_target_stats(p: ELProfile) -> void:
	# Native command controls: a payment hit kills the accepted target before
	# CANV/PLMR reads it. Global modifiers remain; personal wall boosts detach.
	for modifier: String in ["WRBN", "ENWO", "WLLV", "WLIF"]:
		for spell: String in ["CANV", "PLMR"]:
			var d := board(p, [], [{"card": "TIWR", "owner": 0}, {"card": "TIWR", "owner": 1}, {"card": "GBAT", "owner": 1}])
			var target := 2
			if modifier in ["WLLV", "WLIF"]:
				d._summon(0, modifier)
				target = 5
				d.creatures[target].sick = false
				check(d.use_ability(target, "lava_power" if modifier == "WLLV" else "hellfire_health", -1, -1, 3), p.id + " retained target wall ability")
			else:
				d._give_card(0, modifier)
				cast(d, modifier)
			for code: String in ["REDR", "MNTH"]:
				d._give_card(0, code)
				cast(d, code, target if code == "REDR" else -1)
			d.creatures[target].damage = d.creatures[target].toughness - 1
			d.heroes[0].health = 20
			d.heroes[0].mana = 50
			d.heroes[1].health = 20
			d._give_card(0, spell)
			cast(d, spell, target)
			var stats: Array = {"WRBN": [3, 3], "ENWO": [2, 4], "WLLV": [1, 8], "WLIF": [1, 10]}[modifier]
			var expected := [20 + int(stats[1]), 20 - int(stats[0])] if spell == "CANV" else [int(stats[1]) + (int(stats[0]) if p.id == "el2" else 0), 20]
			check(not d.creatures.has(target) and [d.heroes[0].health, d.heroes[1].health] == expected, p.id + " retained " + modifier + " " + spell)

func pale_dispel_control(p: ELProfile) -> void:
	var d := board(p, ["SHSK", "COMT", "CLNP"], [{"card": "SMFX", "owner": 0}])
	cast(d, "SHSK", 2)
	cast(d, "COMT", 2, -1, 4)
	cast(d, "CLNP", 2, effect(d, 2, "SHSK"))
	check(d.creatures.has(2) and d.in_plane(2), "BLUE009 normal Pale dissipation deferred")
