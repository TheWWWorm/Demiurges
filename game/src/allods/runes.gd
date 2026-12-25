class_name ELAllodsRunes
extends RefCounted
## The runes of the Allods. A rune is general, as in Evil Islands: a hero owns
## kinds of them ("IREF") and puts them on any cards they can mean something
## for, up to eight on one copy. The card and its runes together are a version of
## the card, "IS01+EF+EF+TG", which has a row of its own beside the spells: a
## cost, a text and a rule worked out here from the card and the runes. The part
## behind the card, "EF+EF+TG", is the set. A set is always written in the order
## of KINDS, so it does not matter which rune was put on first.
const Data = preload("res://src/allods/data.gd")

## In the order they are listed and numbered in a cast command. The names and
## the stones are those of Evil Islands; [English, Russian].
const KINDS := {
	"IREF": {"name": ["Extra Effect", "Усиление"], "stone": 9, "about": ["The numbers of a spell grow; a creature arrives stronger.", "Числа заклинания растут, а существо выходит на поле сильнее."]},
	"IRTG": {"name": ["Extra Targets", "Дополнительная цель"], "stone": 3, "about": ["One more random creature gets the same.", "То же самое получает ещё одно случайное существо."]},
	"IRAR": {"name": ["Extra Area", "Расширение области"], "stone": 6, "about": ["Every creature the card can reach gets the same.", "То же самое получают все существа, до которых карта может дотянуться."]},
	"IRDU": {"name": ["Extra Duration", "Продление"], "stone": 12, "about": ["What ends by itself ends one turn later.", "То, что проходит само, проходит на один ход позже."]},
	"IRFI": {"name": ["Enemy Filter", "Только враги"], "stone": 17, "about": ["What strikes both sides spares your own.", "То, что бьёт обе стороны, не задевает своих."]},
	"IREN": {"name": ["Economy", "Экономия"], "stone": 14, "about": ["The card costs less ether, but your hero loses some health.", "Карта стоит меньше эфира, но ваш герой теряет немного здоровья."]},
	"IRRA": {"name": ["Haste", "Стремительность"], "stone": 1, "about": ["A creature can attack on the turn it arrives.", "Существо может атаковать в тот же ход, когда появилось."]},
}
const MARK := "+"
## Runes on one copy of a card.
const MOST := 8
## Kinds whose second stone adds as much again; of the others one says it all.
const REPEATS := ["IREF", "IRTG", "IRDU"]

## The recipes of the first version of these cards, kept in older saves and
## decks: the spell each was for and the rune that does the same now.
const FORMER := {"IR01": "IS01+EF", "IR02": "IS01+TG", "IR03": "IS02+AR", "IR04": "IS02+DU", "IR05": "IS03+FI", "IR06": "IS03+EF",
	"IR07": "IS05+AR", "IR08": "IS05+EF", "IR09": "IS06+TG", "IR10": "IS06+AR", "IR11": "IS10+TG", "IR12": "IS10+DU", "IR13": "IE10+TG",
	"IR14": "IE10+DU", "IR15": "IE15+FI", "IR16": "IE15+EF", "IR17": "IL06+EF", "IR18": "IL06+TG", "IR19": "IL10+TG", "IR20": "IL07+TG"}

## What Extra Effect does to a spell: how much dearer it gets, the numbers the
## rules read (usual, with one rune; every further rune adds the same step) and
## the words of the text that change with them, see _filled. A creature gets
## +1/+1, a large one +2/+2, instead.
const GROWN := {
	"IS01": {"price": 2, "hit": [1, 4], "en": ["1 damage", "{hit} damage"], "ru": ["1 урон", "{hit} [урон|урона|урона]"]},
	"IS02": {"price": 1, "limit": [2, 4], "en": ["2 power", "{limit} power"], "ru": ["не выше 2", "не выше {limit}"]},
	"IS03": {"price": 2, "hit": [2, 4], "en": ["2 damage", "{hit} damage"], "ru": ["по 2 урона", "по {hit} урона"]},
	"IS04": {"price": 2, "hit": [3, 5], "rest": [1, 2], "en": ["3 damage", "{hit} damage", "and 1 to", "and {rest} to"], "ru": ["3 урона", "{hit} [урон|урона|урона]", "по 1", "по {rest}"]},
	"IS05": {"price": 2, "hit": [2, 4], "en": ["2 damage", "{hit} damage"], "ru": ["2 урона", "{hit} урона"]},
	"IS07": {"price": 1, "blunt": [2, 4], "en": ["−2 power", "−{blunt} power"], "ru": ["на 2", "на {blunt}"]},
	"IS08": {"price": 1, "heal": [4, 7], "en": ["up to 4", "up to {heal}"], "ru": ["до 4 единиц", "до {heal} [единицы|единиц|единиц]"]},
	"IS11": {"price": 2, "draw": [0, 1], "en": ["Take one into your hand.", "Take one into your hand and draw [another spell|{draw} more spells|{draw} more spells]."], "ru": ["Возьмите одно из них в руку.", "Возьмите одно из них в руку и ещё [одно|{draw}|{draw}] наугад."]},
	"IS12": {"price": 2, "hit": [4, 6], "en": ["4 damage", "{hit} damage"], "ru": ["4 урона", "{hit} урона"]},
	"IS13": {"price": 1, "more": [0, 2], "en": ["equal to its power", "equal to its power plus {more}"], "ru": ["равный своей силе", "равный своей силе плюс {more}"]},
	"IS14": {"price": 2, "draw": [2, 3], "en": ["two spells", "{draw} spells"], "ru": ["два заклинания", "{draw} [заклинание|заклинания|заклинаний]"]},
	"IS16": {"price": 1, "save": [3, 5], "en": ["costs 3 less", "costs {save} less"], "ru": ["на 3 эфира", "на {save} эфира"]},
	"IS17": {"price": 2, "draw": [1, 2], "en": ["Draw a piece of gear. If none is available, draw a spell.", "Draw {draw} pieces of gear. For each that is missing, draw a spell."], "ru": ["Возьмите предмет снаряжения. Если их больше нет, возьмите заклинание.", "Возьмите {draw} [предмет|предмета|предметов] снаряжения. За каждый недостающий возьмите заклинание."]},
	"IS18": {"price": 1, "heal": [2, 5], "en": ["up to 2", "up to {heal}"], "ru": ["до 2 единиц", "до {heal} [единицы|единиц|единиц]"]},
	"IS19": {"price": 1, "hit": [1, 3], "en": ["1 damage", "{hit} damage"], "ru": ["1 урон", "{hit} [урон|урона|урона]"]},
	"IS20": {"price": 2, "draw": [1, 2], "en": ["Draw a spell.", "Draw {draw} spells."], "ru": ["Возьмите заклинание.", "Возьмите {draw} [заклинание|заклинания|заклинаний]."]},
	"IE01": {"price": 1, "toughness": [2, 4], "en": ["+0/+2", "+0/+{toughness}"], "ru": ["+0/+2", "+0/+{toughness}"]},
	"IE02": {"price": 1, "absorb": [1, 2], "en": ["the first 1 damage", "the first {absorb} damage"], "ru": ["первую единицу урона", "первые {absorb} [единицу|единицы|единиц] урона"]},
	"IE03": {"price": 2, "power": [3, 5], "toughness": [2, 3], "hit": [3, 5], "en": ["+3/+2", "+{power}/+{toughness}", "deal 3", "deal {hit}"], "ru": ["+3/+2", "+{power}/+{toughness}", "3 урона", "{hit} урона"]},
	"IE04": {"price": 1, "toughness": [1, 2], "heal": [2, 4], "en": ["+0/+1", "+0/+{toughness}", "up to 2", "up to {heal}"], "ru": ["+0/+1", "+0/+{toughness}", "до 2", "до {heal}"]},
	"IE06": {"price": 1, "power": [1, 3], "en": ["+1 power", "+{power} power"], "ru": ["+1 к силе", "+{power} к силе"]},
	"IE07": {"price": 1, "power": [3, 5], "en": ["+3 power", "+{power} power"], "ru": ["+3 к силе", "+{power} к силе"]},
	"IE08": {"price": 2, "hit": [2, 4], "en": ["2 damage", "{hit} damage"], "ru": ["2 урона", "{hit} урона"]},
	"IE09": {"price": 1, "power": [-2, -4], "en": ["−2 power", "−{power} power"], "ru": ["на 2", "на {power}"]},
	"IE13": {"price": 1, "guard": [1, 3], "en": ["+1 power", "+{guard} power"], "ru": ["+1 к силе", "+{guard} к силе"]},
	"IE14": {"price": 2, "hit": [1, 2], "en": ["1 damage", "{hit} damage"], "ru": ["1 урон", "{hit} урона"]},
	"IE15": {"price": 2, "hit": [1, 2], "en": ["1 damage", "{hit} damage"], "ru": ["по 1 урону", "по {hit} урона"]},
	"IE16": {"price": 1, "ether": [2, 1], "en": ["Regeneration 2", "Regeneration {ether}", "have 2 ether", "have {ether} ether"], "ru": ["регенерацию 2", "регенерацию {ether}", "2 эфира", "{ether} [эфир|эфира|эфира]", "они у вас есть", "он у вас есть"]},
	"IE17": {"price": 2, "draw": [1, 2], "en": ["Draw a spell.", "Draw {draw} spells."], "ru": ["Возьмите заклинание.", "Возьмите {draw} [заклинание|заклинания|заклинаний]."]},
	"IL06": {"price": 1, "hit": [3, 4], "en": ["3 damage", "{hit} damage"], "ru": ["3 урона", "{hit} урона"]},
	"IL08": {"price": 1, "limit": [4, 6], "en": ["cost 4 or less", "cost {limit} or less"], "ru": ["до 4", "до {limit}"]},
	"IL09": {"price": 1, "heal": [3, 6], "en": ["up to 3", "up to {heal}"], "ru": ["до 3 единиц", "до {heal} [единицы|единиц|единиц]"]},
	"IL10": {"price": 2, "draw": [1, 2], "en": ["draw a spell", "draw {draw} spells"], "ru": ["Возьмите заклинание.", "Возьмите {draw} [заклинание|заклинания|заклинаний]."]},
	"IL12": {"price": 1, "power": [2, 4], "loss": [2, 3], "en": ["+2 power", "+{power} power", "loses 2", "loses {loss}"], "ru": ["+2 к силе", "+{power} к силе", "2 единицы", "{loss} [единицу|единицы|единиц]"]},
}

## What Extra Duration prolongs: the words of the text that give the term, what
## stands there with one rune and with several, where {n} is their number and
## {more} one more. An empty first word means a sentence added to the text.
const PROLONGED := {
	"IC11": {"en": ["until your next turn", "until the end of your next attack", "through your next {n} attacks"],
		"ru": ["до вашего следующего хода", "до конца вашей следующей атаки", "в течение {n} ваших следующих атак"]},
	"IS02": {"en": ["", "It also skips its next normal ready step.", "It also skips its next {n} normal ready steps."],
		"ru": ["", "Оно пропустит и следующую обычную подготовку.", "Оно пропустит и {n} [следующую обычную подготовку|следующие обычные подготовки|следующих обычных подготовок]."]},
	"IS06": {"en": ["", "It stays ready when it attacks this turn."], "ru": ["", "Атака в этот ход его не утомит."]},
	"IS07": {"en": ["this turn", "this turn and through their owner’s next attack", "this turn and through their owner’s next {n} attacks"],
		"ru": ["до конца хода", "до конца следующей атаки их владельца", "в течение этой и {n} следующих атак их владельца"]},
	"IS10": {"en": ["this turn", "until the end of your next attack", "this turn and through your next {n} attacks"],
		"ru": ["до конца хода", "до конца вашей следующей атаки", "в течение этого хода и {n} ваших следующих атак"]},
	"IS15": {"en": ["its next normal ready step", "its next two normal ready steps", "its next {more} normal ready steps"],
		"ru": ["следующую обычную подготовку", "две следующие обычные подготовки", "{more} [следующую обычную подготовку|следующие обычные подготовки|следующих обычных подготовок]"]},
	"IS16": {"en": ["this turn.", "this turn or during your next attack.", "this turn or during your next {n} attacks."],
		"ru": ["В этот ход следующее заклинание", "До конца вашей следующей атаки ближайшее заклинание", "В этот ход и в {n} [вашу следующую атаку|ваши следующие атаки|ваших следующих атак] ближайшее заклинание"]},
	"IE10": {"en": ["until the end of its owner’s next attack", "until the end of its owner’s second attack from now", "until its owner’s next {more} attacks are over"],
		"ru": ["до конца следующей атаки владельца", "в течение двух следующих атак владельца", "в течение {more} следующих атак владельца"]},
	"IE11": {"en": ["During this hero’s next attack", "During each of this hero’s next two attacks", "During each of this hero’s next {more} attacks"],
		"ru": ["В следующей фазе атаки", "В каждой из двух следующих фаз атаки", "В каждой из {more} следующих фаз атаки"]},
	"IE17": {"en": ["", "At the start of your next turn you see it again.", "At the start of each of your next {n} turns you see it again."],
		"ru": ["", "В начале следующего хода вы снова её увидите.", "В начале каждого из {n} следующих ходов вы снова её увидите."]},
	"IL04": {"en": ["this turn", "this turn and through their owner’s next attack", "this turn and through their owner’s next {n} attacks"],
		"ru": ["до конца хода", "до конца следующей атаки их владельца", "в течение этого хода и {n} следующих атак их владельца"]},
	"IL08": {"en": ["at the end of this attack", "at the end of your next attack", "once your next {n} attacks are over"],
		"ru": ["в конце этой атаки", "в конце вашей следующей атаки", "после {n} ваших следующих атак"]},
}

## Cards whose effect strikes both sides, and their words with the filter.
const FILTERED := {
	"IS03": {"price": 2, "en": ["every creature, including yours", "every enemy creature, sparing yours"], "ru": ["всем существам, в том числе своим", "всем существам врага, не задев своих"]},
	"IE15": {"price": 2, "en": ["every ground creature on both sides", "every ground creature of the enemy"], "ru": ["всем наземным существам обеих сторон", "всем наземным существам врага"]},
	"IL12": {"price": 1, "en": ["its controller loses 2 health", "the enemy hero loses 2 health"], "ru": ["его герой теряет", "герой врага теряет"]},
}

## Cards that already work on several creatures and can reach still more, with
## what the wider area costs.
const WIDER := {
	"IC05": [2, "Dearer creatures get the bonus as well.", "Прибавку получают и более дорогие существа."],
	"IC15": [1, "The enemy's ground creatures are hit as well.", "Наземным существам врага тоже."],
	"IE14": [2, "Enemy creatures that stay behind are hit as well.", "Достаётся и тем врагам, что не пошли в атаку."],
	"IE15": [1, "Flyers burn as well.", "Летающим тоже.", "The enemy's flyers burn as well.", "И его летающим тоже."],
	"IS05": [1, "Enemy creatures that stay behind are hit as well.", "Достаётся и тем врагам, что не пошли в атаку."],
	"IS20": [2, "The creatures of both sides are freed of their enemy's enchantments as well.", "С существ обеих сторон чары их врагов снимаются тоже."],
}

## The weight of a card's targeted effect where it is not the card's cost: a
## creature's body has no part in it. Half of it, rounded up, is the price of
## one more target, twice that the price of all: the area always costs more.
const WEIGHT := {"IC03": 6, "IC08": 1, "IC11": 2, "IC13": 3, "IC20": 3, "IC23": 4, "IC29": 5, "IL01": 1, "IL05": 3, "IS04": 2, "IS13": 6, "IL12": 3, "IE06": 3, "IE07": 4, "IE08": 3, "IE09": 3}
## Prices the rule would miss, by version.
const PRICE := {"IC03+TG": 2, "IC03+AR": 3, "IC29+TG": 2, "IC29+AR": 4, "IS02+AR": 2, "IS06+AR": 3, "IS10+AR": 3, "IE11+DU": 2, "IL08+DU": 2}

## The words of a further target where the usual ones do not fit: one, several.
const ONE_MORE := {
	"IC20": ["The bolt also hits one more random enemy creature.", "Залп задевает ещё одно случайное существо врага.",
		"The bolt also hits {n} more random enemy creatures.", "Залп задевает ещё {n} [случайное существо|случайных существа|случайных существ] врага."],
	"IL01": ["The same for one more random creature from there.", "Затем то же самое ещё с одним случайным существом оттуда.",
		"The same for {n} more random creatures from there.", "Затем то же самое ещё с {n} случайными существами оттуда."],
	"IL05": ["Revive one more random creature of that cost from there.", "Верните ещё одно случайное существо такой стоимости оттуда.",
		"Revive {n} more random creatures of that cost from there.", "Верните ещё {n} [случайное существо|случайных существа|случайных существ] такой стоимости оттуда."],
	"IL08": ["The same for one more random creature of that cost.", "То же самое ещё с одним случайным существом такой стоимости.",
		"The same for {n} more random creatures of that cost.", "То же самое ещё с {n} случайными существами такой стоимости."],
	"IL09": ["Return one more random creature.", "Верните ещё одно случайное существо.",
		"Return {n} more random creatures.", "Верните ещё {n} [случайное существо|случайных существа|случайных существ]."],
	"IS04": ["One more random enemy creature takes the full blow.", "Ещё одно случайное существо врага получает полный удар.",
		"{n} more random enemy creatures take the full blow.", "Ещё {n} [случайное существо|случайных существа|случайных существ] врага получают полный удар."],
	"IS14": ["Remove one more random creature to draw as many again.", "Уберите ещё одно случайное существо и возьмите ещё столько же.",
		"Remove up to {n} more random creatures and draw as many again for each.", "Уберите ещё до {n} случайных существ и за каждое возьмите ещё столько же."],
	"IS18": ["Free one more random ally as well.", "Снимите чары ещё с одного случайного своего существа.",
		"Free {n} more random allies as well.", "Снимите чары ещё с {n} случайных своих существ."],
	"IS19": ["The same for one more random enchanted creature of that army.", "То же самое ещё с одним случайным зачарованным существом той же армии.",
		"The same for {n} more random enchanted creatures of that army.", "То же самое ещё с {n} случайными зачарованными существами той же армии."],
}
const ALL := {
	"IC20": ["The bolt hits every enemy creature.", "Залп задевает всех существ врага."],
	"IS18": ["Free all your creatures as well.", "Снимите чары и со всех остальных своих существ."],
	"IS19": ["The same for every other enchanted creature of that army.", "То же самое со всеми остальными зачарованными существами той же армии."],
}
## Texts the area turns into another sentence altogether.
const ANEW := {"IS04": ["Deal 3 damage to every enemy creature.", "Нанесите 3 урона каждому существу врага."]}
## Cards whose target has to meet a condition.
const PICKY := ["IS02", "IS06", "IS09", "IS13", "IS15"]

## Cards that already reach all they could, and those that turn to a hero.
const EVERYONE := ["IC05", "IC15", "IC22", "IC25", "IC27", "IE14", "IE15", "IL04", "IS03", "IS05", "IS07", "IS12"]

static func is_kind(code: String) -> bool:
	return KINDS.has(code)

## Whether `code` is a card with runes. Only whole and well-ordered codes are.
static func is_version(code: String) -> bool:
	var at := code.find(MARK)
	return at > 0 and make(code.left(at), kinds(code)) == code

## Whether a code found in a deck, a shop or a script means a rune at all.
static func is_rune(code: String) -> bool:
	return KINDS.has(code) or FORMER.has(code) or is_version(code)

## The kind of any such code, or "": of a version the first one.
static func kind_of(code: String) -> String:
	return code if KINDS.has(code) else kind(modern(code))

## The card of a version; any other code is returned as it is.
static func base(code: String) -> String:
	return code.get_slice(MARK, 0)

## The runes of a version as one word, "EF+EF+TG", or "".
static func set_of(code: String) -> String:
	var at := code.find(MARK)
	return code.substr(at + 1) if at >= 0 else ""

## The runes of a version one by one, ["IREF", "IREF", "IRTG"].
static func kinds(code: String) -> Array[String]:
	return kinds_in(set_of(code))

## The same of a set alone.
static func kinds_in(set_word: String) -> Array[String]:
	var result: Array[String] = []
	for part in set_word.split(MARK, false): result.append("IR" + part)
	return result

## The first rune of a version, or "".
static func kind(code: String) -> String:
	var at := code.find(MARK)
	return "IR" + code.substr(at + 1, 2) if at >= 0 else ""

## How many stones of the kind `rune` a set holds.
static func count(set_word: String, rune: String) -> int:
	return set_word.count(rune.right(2))

static func has(set_word: String, rune: String) -> bool:
	return set_word.contains(rune.right(2))

## Any kinds as a set, in the order of KINDS. Unknown ones are left out.
static func joined(runes: Array) -> String:
	var parts := PackedStringArray()
	for rune: String in KINDS:
		for copy in runes.count(rune): parts.append(rune.right(2))
	return MARK.join(parts)

## The version of `card` with `runes`: one kind or a list of them, instead of
## those it had; the card itself without any.
static func make(card: String, runes: Variant) -> String:
	return dressed(card, joined(runes if runes is Array else [runes]))

## The version of `card` with a whole set.
static func dressed(card: String, set_word: String) -> String:
	return base(card) + MARK + set_word if not set_word.is_empty() else base(card)

## `code`, a card or a version, with one more rune, or with one taken off.
static func with(code: String, rune: String) -> String:
	return make(code, kinds(code) + ([rune] as Array[String]))

static func without(code: String, rune: String) -> String:
	var left := kinds(code)
	left.erase(rune)
	return make(code, left)

## A set as a number, for a cast command or a hand slot; 0 for none. One rune is
## the place of its kind; of a set, every kind has its own bits, those that can
## repeat four.
static func number(set_word: String) -> int:
	var runes := kinds_in(set_word)
	if runes.size() < 2: return KINDS.keys().find(runes[0]) + 1 if not runes.is_empty() else 0
	var result := 0
	var bit := 0
	for rune: String in KINDS:
		result += runes.count(rune) << bit
		bit += 4 if rune in REPEATS else 1
	return SINGLES + result

## The numbers below this name one rune.
const SINGLES := 8
static func by_number(value: int) -> String:
	if value < 1: return ""
	if value < SINGLES: return str(KINDS.keys()[value - 1]).right(2)
	var bits := value - SINGLES
	var runes := []
	for rune: String in KINDS:
		var wide := 4 if rune in REPEATS else 1
		for copy in bits & ((1 << wide) - 1): runes.append(rune)
		bits >>= wide
	return joined(runes) if bits == 0 and runes.size() in range(2, MOST + 1) else ""

## A code of an older save or deck in today's terms, others unchanged.
static func modern(code: String) -> String:
	if FORMER.has(code): return FORMER[code]
	return make(code, kinds(code)) if code.contains(MARK) else code

## The name of a kind, or of all runes of a version or a set: "Extra Effect ×2, Haste".
static func caption(code: String, ru: bool) -> String:
	if KINDS.has(code): return KINDS[code].name[int(ru)]
	var runes := kinds(code)
	var parts := PackedStringArray()
	for rune: String in KINDS:
		var many := runes.count(rune)
		if many > 0: parts.append(str(KINDS[rune].name[int(ru)]) + (" ×%d" % many if many > 1 else ""))
	return ", ".join(parts)

static func about(rune: String, ru: bool) -> String:
	return KINDS[rune].about[int(ru)]

## A number of the rules of `card` with the set `set_word`: every rune of Extra
## Effect adds the same step to the plain card's number.
static func value(card: String, key: String, set_word := "") -> int:
	var numbers: Array = GROWN[card][key]
	return int(numbers[0]) + count(set_word, "IREF") * (int(numbers[1]) - int(numbers[0]))

# --- What fits ------------------------------------------------------------------

## Why one more `rune` would mean nothing on `code`, a card or a version of one,
## or "" when it fits.
static func refusal(profile: ELProfile, code: String, rune: String) -> String:
	var card := base(code)
	var plain := _plain_refusal(profile, card, rune)
	if not plain.is_empty() or card == code: return plain
	var there := set_of(code)
	if kinds(code).size() >= MOST: return "This card already holds eight runes."
	if rune == "IRTG" and has(there, "IRAR"): return "It already reaches everyone."
	if rune == "IRAR" and has(there, "IRTG"): return "Take off “Extra Targets” first: an area reaches everyone anyway."
	if not has(there, rune): return ""
	if rune not in REPEATS: return "This rune is already on the card. A second one would do nothing."
	if rune == "IRDU" and Data.CARDS.has(card) and PROLONGED[card].en.size() < 3: return "It already lasts for the whole turn."
	if rune == "IREF" and card == "IE16": return "It cannot get any cheaper."
	if rune == "IREF" and card in ["IL08", "IS16"]:
		# A number that already covers the dearest card there is.
		var dearest := 0
		for other: String in profile.table("CombatSpells"):
			if not other.contains(MARK) and (card == "IS16" or profile.table("CombatCreatures").has(other)): dearest = maxi(dearest, int(profile.table("CombatSpells")[other].get("Cost", 0)))
		if value(card, "limit" if card == "IL08" else "save", there) >= dearest: return "It already covers the dearest card."
	return ""

static func _plain_refusal(profile: ELProfile, card: String, rune: String) -> String:
	var spells := profile.table("CombatSpells")
	if not KINDS.has(rune) or not spells.has(card): return "This card takes no rune."
	var rule := ELCatalog.rule(profile, card)
	if rule.is_empty() or ELDuelCosts.artifact(profile, card): return "This card takes no rune."
	if rule.get("variable", false): return "You choose its strength yourself when you cast it."
	var creature: Dictionary = profile.table("CombatCreatures").get(card, {}) if rule.get("effect") == "summon" else {}
	if rune == "IREN": return "" if int(spells[card].get("Cost", 0)) > 0 else "This card costs no ether."
	if rune == "IRRA":
		if creature.is_empty(): return "Only a creature can hurry."
		var flags: Variant = creature.get("Flags", [])
		if card in ELCatalog.PALE_SUMMONS: return "It arrives in the Colourless Plane and cannot attack from there."
		if card == "IC25" or (flags is Array and flags.has("NSS")): return "It can already attack on the turn it arrives."
		return "This creature never attacks." if flags is Array and flags.has("NoAttack") else ""
	if rune == "IREF" and not creature.is_empty(): return ""
	return _island_refusal(card, rune) if Data.CARDS.has(card) else _host_refusal(rule, card, rune)

static func _island_refusal(card: String, rune: String) -> String:
	var row: Dictionary = Data.CARDS[card]
	var target := str(row.get("target", "none"))
	var creature: bool = row.type == "Creature"
	match rune:
		"IREF": return "" if GROWN.has(card) else "It has no numbers that could grow."
		"IRFI": return "" if FILTERED.has(card) else "It does no harm to your own side."
		"IRDU":
			if PROLONGED.has(card): return ""
			if creature: return "Nothing about this creature runs out."
			return "It already lasts for the whole battle." if row.type == "Enchantment" else "It acts at once: there is nothing to prolong."
		"IRTG", "IRAR":
			if rune == "IRAR" and WIDER.has(card): return ""
			if EVERYONE.has(card): return "It already reaches everyone it can."
			if rune == "IRAR" and target == "grave": return "An area lies on the battlefield, not in a graveyard."
			if target in ["enemy", "ally", "grave", "enchantment"] or card == "IC20": return ""
			if row.timing == "Basic": return "It has no ability that could reach further."
			return "Its ability needs no target." if creature else "It turns to a hero, not to creatures."
	return ""

## The effects of the original cards that can be repeated on another creature
## without a price, a choice or a trade that belongs to the first one.
const REPEATED := ["damage", "enchant", "destroy", "hunger", "unsummon"]
const SINGLE := ["ALST", "WTLK"]

static func _host_refusal(rule: Dictionary, card: String, rune: String) -> String:
	var effect := str(rule.get("effect", ""))
	var target := str(rule.get("target", "none"))
	match rune:
		"IREF":
			if effect == "mana": return "The ether gained would only pay for the rune."
			if effect == "enchant": return "" if int(rule.get("power", 0)) != 0 or int(rule.get("toughness", 0)) != 0 else "It has no numbers that could grow."
			return "" if effect in ["damage", "wave", "draw", "heal", "random_discard"] and int(rule.get("amount", 0)) > 0 else "It has no numbers that could grow."
		"IRTG", "IRAR":
			if effect == "summon": return "Its arrival needs no target."
			if effect == "wave": return "It already reaches everyone it can."
			if target not in ["creature", "any"]: return "It turns to a hero, not to creatures."
			return "" if effect in REPEATED and not rule.has("splash_side") and card not in SINGLE and card not in ELCatalog.CONTROL else "Its price and its terms belong to a single creature."
		"IRFI": return "" if effect == "wave" and str(rule.get("scope", "enemy")) in ["all", "ground", "flying"] else "It does no harm to your own side."
		"IRDU":
			if effect == "summon": return "Nothing about this creature runs out."
			return "It keeps its own term." if effect == "enchant" else "It acts at once: there is nothing to prolong."
	return ""

# --- What it costs and says -----------------------------------------------------

## Ether saved by Economy, and the health it takes instead.
const HEALTH_PER_ETHER := 2
static func saving(cost: int) -> int:
	return mini(cost, 1 + int(cost >= 4) + int(cost >= 7))

static func toll(cost: int) -> int:
	return saving(cost) * HEALTH_PER_ETHER

## The cost of `card` with a whole set: each rune adds its own price.
static func full_cost(profile: ELProfile, card: String, set_word: String) -> int:
	var result := int(profile.table("CombatSpells")[card].get("Cost", 0))
	for rune in kinds_in(set_word): result += price(profile, card, rune)
	return maxi(0, result)

## The ether the rune adds to the cost of `card`.
static func price(profile: ELProfile, card: String, rune: String) -> int:
	var code := make(card, rune)
	if PRICE.has(code): return PRICE[code]
	var cost := int(profile.table("CombatSpells")[card].get("Cost", 0))
	var rule := ELCatalog.rule(profile, card)
	var summon: bool = rule.get("effect") == "summon"
	match rune:
		"IREN": return -saving(cost)
		"IRRA": return 1 + int(cost >= 4)
		"IREF":
			if summon: return size(cost)
			if GROWN.has(card): return GROWN[card].price
			return 1 if rule.effect in ["enchant", "heal"] else 2
		"IRDU": return 1
		"IRFI": return FILTERED[card].price if FILTERED.has(card) else 2
		"IRAR": if WIDER.has(card): return WIDER[card][0]
	var one := maxi(1, ceili(int(WEIGHT.get(card, cost)) / 2.0))
	return one * (2 if rune == "IRAR" else 1)

## The bonus of a creature that arrives with Extra Effect, for each such rune.
static func size(cost: int) -> int:
	return 1 + int(cost >= 4)

## By how much Extra Effect raises an original spell's number.
static func raised(number_now: int, effect: String) -> int:
	if effect in ["draw", "random_discard"]: return number_now + 1
	if effect == "heal": return number_now + maxi(2, number_now / 2)
	return number_now + signi(number_now) * 2 if effect != "wave" else number_now + 1

## The rule of an original card's version. Extra Effect changes its numbers; a
## card that is to reach further must be aimed at a creature, not at a hero.
static func host_rule(rule: Dictionary, set_word: String) -> Dictionary:
	var result := rule.duplicate()
	if (has(set_word, "IRTG") or has(set_word, "IRAR")) and rule.get("target") == "any": result.target = "creature"
	if rule.effect == "summon": return result
	for key: String in ["power", "toughness"] if rule.effect == "enchant" else ["amount", "amount_el2"]:
		var plain := int(rule.get(key, 0))
		if plain != 0: result[key] = plain + count(set_word, "IREF") * (raised(plain, str(rule.effect)) - plain)
	return result

## The text of `card` with a whole set, one sentence after the other: what the
## card does with its new numbers, how long, to whom else, and what the runes
## give or take besides.
static func text(profile: ELProfile, card: String, set_word: String, plain: String, ru: bool) -> String:
	var lang := "ru" if ru else "en"
	var i := int(ru)
	var island := Data.CARDS.has(card)
	var rule := ELCatalog.rule(profile, card)
	var cost := int(profile.table("CombatSpells")[card].get("Cost", 0))
	var strong := count(set_word, "IREF")
	var longer := count(set_word, "IRDU")
	var further := count(set_word, "IRTG")
	var anew: bool = ANEW.has(card) and has(set_word, "IRAR")
	var body := str(ANEW[card][i]) if anew else plain
	var parts := PackedStringArray()
	if has(set_word, "IRFI"):
		if island: body = _reword(body, FILTERED[card][lang])
		else: parts.append("Ваши существа не страдают." if ru else "Your own creatures are spared.")
	if strong > 0 and rule.effect != "summon":
		if island: body = _reword(body, GROWN[card][lang], card, set_word, anew)
		else: parts.append(_host_growth(rule, strong, ru))
	if longer > 0:
		var term := _filled(str(PROLONGED[card][lang][mini(longer, 2)]), {"n": longer, "more": longer + 1})
		if str(PROLONGED[card][lang][0]).is_empty(): parts.append(term)
		else: body = _reword(body, [PROLONGED[card][lang][0], term])
	if further > 0: parts.append(_filled(_further(card, rule, ONE_MORE.get(card, []), false, ru, further > 1), {"n": further}))
	if has(set_word, "IRAR") and not anew:
		if WIDER.has(card): parts.append(str(WIDER[card][i + (3 if WIDER[card].size() > 3 and has(set_word, "IRFI") else 1)]))
		else: parts.append(_further(card, rule, ALL.get(card, []), true, ru))
	if strong > 0 and rule.effect == "summon": parts.append(("Выходит на поле с +%d/+%d." if ru else "Arrives with +%d/+%d.") % [size(cost) * strong, size(cost) * strong])
	if has(set_word, "IRRA"): parts.append("Стремительность: может атаковать в ход призыва." if ru else "Haste: it can attack on the turn it arrives.")
	if has(set_word, "IREN"):
		var n := toll(cost)
		parts.append(("Ваш герой теряет %d %s здоровья." % [n, "единицы" if n < 5 else "единиц"]) if ru else "Your hero also loses %d health." % n)
	# A creature without an ability has nothing to say besides.
	if island and Data.CARDS[card].timing == "Basic": body = ""
	return (body.strip_edges() + " " + " ".join(parts)).strip_edges()

static func _further(card: String, rule: Dictionary, own: Array, every: bool, ru: bool, several := false) -> String:
	if not own.is_empty(): return own[int(ru) + (2 if several else 0)]
	if not Data.CARDS.has(card):
		if every: return "То же самое со всеми остальными подходящими существами той же армии." if ru else "The same for every other eligible creature of that army."
		if several: return "То же самое ещё с {n} случайными существами той же армии." if ru else "The same for {n} more random creatures of that army."
		return "То же самое ещё с одним случайным существом той же армии." if ru else "The same for one more random creature of that army."
	var ally: bool = Data.CARDS[card].get("target") == "ally"
	var picky := PICKY.has(card)
	if rule.effect == "enchant" or card == "IC11":
		var what := ("То же усиление" if ru else "same strength") if card == "IC11" else ("Те же чары" if ru else "same enchantment")
		if ru:
			if every: return "%s получают все остальные %s." % [what, "ваши существа" if ally else "существа врага"]
			if several: return "%s получают ещё {n} [случайное существо|случайных существа|случайных существ]%s." % [what, " вашей армии" if ally else " врага"]
			return "%s получает ещё одно случайное %s." % [what, "ваше существо" if ally else "существо врага"]
		if every: return "%s get the %s." % ["All your other creatures" if ally else "All other enemy creatures", what]
		if several: return "{n} more random %s get the %s." % ["allies" if ally else "enemy creatures", what]
		return "One more random %s gets the %s." % ["ally" if ally else "enemy creature", what]
	if ru:
		if every: return "То же самое со всеми остальными %s%s." % ["подходящими " if picky else "", "своими существами" if ally else "существами врага"]
		if several: return "То же самое ещё с {n} случайными %s%s." % ["подходящими " if picky else "", "своими существами" if ally else "существами врага"]
		return "То же самое ещё с одним случайным %s%s." % ["подходящим " if picky else "", "своим существом" if ally else "существом врага"]
	if every: return "The same for every other %s%s." % ["eligible " if picky else "", "ally" if ally else "enemy creature"]
	if several: return "The same for {n} more random %s%s." % ["eligible " if picky else "", "allies" if ally else "enemy creatures"]
	return "The same for one more random %s%s." % ["eligible " if picky else "", "ally" if ally else "enemy creature"]

static func _host_growth(rule: Dictionary, strong: int, ru: bool) -> String:
	var effect := str(rule.effect)
	if effect == "enchant":
		var more := host_rule(rule, "EF")
		var by := "%+d/%+d" % [strong * (int(more.get("power", 0)) - int(rule.get("power", 0))), strong * (int(more.get("toughness", 0)) - int(rule.get("toughness", 0)))]
		return ("Чары дают ещё %s." if ru else "The enchantment gives %s more.") % by
	var n := strong * (raised(int(rule.amount), effect) - int(rule.amount))
	var words := {"draw": ["And [one more spell|{n} more spells|{n} more spells].", "И ещё [одно заклинание|{n} заклинания|{n} заклинаний]."],
		"random_discard": ["And [one more card|{n} more cards|{n} more cards].", "И ещё [одну карту|{n} карты|{n} карт]."],
		"heal": ["Heals {n} more.", "Лечит на {n} больше."]}
	return _filled(words.get(effect, ["Deals {n} more damage.", "Урон больше на {n}."])[int(ru)], {"n": n})

## `plain` with other words: each pair is what stood there and what stands there
## now. `loose`: a sentence written anew need not have them all.
static func _reword(plain: String, words: Array, card := "", set_word := "", loose := false) -> String:
	var result := plain
	var numbers := {}
	for key: String in GROWN.get(card, {}):
		if GROWN[card][key] is Array and key not in ["en", "ru"]: numbers[key] = absi(value(card, key, set_word))
	for n in range(0, words.size(), 2):
		var at := result.find(words[n])
		if at < 0:
			if not loose: push_error("The text of a rune does not match its card: " + str(words[n]))
			continue
		result = result.left(at) + _filled(words[n + 1], numbers) + result.substr(at + str(words[n]).length())
	return result

## Puts numbers into a sentence: {hit} is the number of that name, and [a|b|c]
## the form that goes with it, as with 1, with 2 and with 5.
static func _filled(words: String, numbers: Dictionary) -> String:
	var result := words
	while result.contains("["):
		var from := result.find("[")
		var to := result.find("]", from)
		var forms := result.substr(from + 1, to - from - 1).split("|")
		# The number the forms go with stands before them, or in them.
		var key := ""
		for name: String in numbers:
			if words.contains("{%s}" % name): key = name
		var last := -1
		for name: String in numbers:
			var at := result.rfind("{%s}" % name, from)
			if at > last:
				last = at
				key = name
		var n := int(numbers[key])
		var form := 2
		if n % 10 == 1 and n % 100 != 11: form = 0
		elif n % 10 in [2, 3, 4] and n % 100 not in [12, 13, 14]: form = 1
		result = result.left(from) + forms[form] + result.substr(to + 1)
	for name: String in numbers: result = result.replace("{%s}" % name, str(numbers[name]))
	return result
