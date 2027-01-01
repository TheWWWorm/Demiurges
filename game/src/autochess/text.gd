class_name ELAutochessText
extends RefCounted
## Texts of the autochess mode. Written in English in the code; shown in
## Russian when the installed game's texts are Russian. Formatted lines
## ("+%d defense.") are matched against their templates, so descriptions
## built from numbers translate as well; anything unknown falls back to the
## remake's shared dictionary and then to the English text.

static var _patterns: Array = []
static var _cache: Dictionary = {}

static func t(profile: ELProfile, text: String) -> String:
	if text.is_empty() or ELRemakeText.language(profile) != "ru": return text
	if _cache.has(text): return _cache[text]
	var result := _russian(text, 0)
	if result == text: result = ELRemakeText.t(text, profile)
	_cache[text] = result
	return result

static func _russian(text: String, depth: int) -> String:
	if RU.has(text): return RU[text]
	if depth > 2: return text
	for pattern: Array in _compiled():
		var found: RegExMatch = (pattern[0] as RegEx).search(text)
		if found == null: continue
		var values: Array = []
		for index in range(1, found.get_group_count() + 1):
			var value := found.get_string(index)
			if String(pattern[2][index - 1]) == "s": value = _fragment(value, depth + 1)
			values.append(value)
		return _fill(String(pattern[1]), values)
	# Several sentences: translate each.
	if text.contains(". ") and not RU.has(text):
		var parts := text.split(". ")
		if parts.size() > 1:
			var out := PackedStringArray()
			for index in parts.size():
				var piece := parts[index] + ("." if index < parts.size() - 1 else "")
				out.append(_russian(piece, depth + 1))
			var joined := " ".join(out)
			if joined != text: return joined
	return text

static func _fragment(value: String, depth: int) -> String:
	if RU.has(value): return RU[value]
	if value.contains(", "):
		var pieces := PackedStringArray()
		for piece: String in value.split(", "): pieces.append(_russian(piece, depth))
		return ", ".join(pieces)
	if value.begins_with(" (") and value.ends_with(")"):
		return " (" + _fragment(value.substr(2, value.length() - 3), depth) + ")"
	return _russian(value, depth)

static func _compiled() -> Array:
	if not _patterns.is_empty(): return _patterns
	var placeholder := RegEx.create_from_string("%(?:\\+)?(?:\\.\\d)?[dsf]|%%")
	for key: String in RU:
		if not key.contains("%"): continue
		var expression := "^"
		var kinds: Array[String] = []
		var at := 0
		for found: RegExMatch in placeholder.search_all(key):
			expression += _escape(key.substr(at, found.get_start() - at))
			var token := found.get_string()
			if token == "%%": expression += "%"
			elif token.ends_with("s"):
				expression += "(.+?)"
				kinds.append("s")
			else:
				expression += "([-+]?\\d+(?:\\.\\d+)?)"
				kinds.append("d")
			at = found.get_end()
		expression += _escape(key.substr(at)) + "$"
		var regex := RegEx.create_from_string(expression)
		if regex.is_valid(): _patterns.append([regex, RU[key], kinds])
	# Longer templates first, so specific lines win over general ones.
	_patterns.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as RegEx).get_pattern().length() > (b[0] as RegEx).get_pattern().length())
	return _patterns

static func _escape(text: String) -> String:
	var out := ""
	for character in text:
		if "\\^$.|?*+()[]{}".contains(character): out += "\\"
		out += character
	return out

static func _fill(template: String, values: Array) -> String:
	var placeholder := RegEx.create_from_string("%(?:\\+)?(?:\\.\\d)?[dsf]|%%")
	var out := ""
	var at := 0
	var index := 0
	for found: RegExMatch in placeholder.search_all(template):
		out += template.substr(at, found.get_start() - at)
		var token := found.get_string()
		if token == "%%": out += "%"
		else:
			out += String(values[index]) if index < values.size() else ""
			index += 1
		at = found.get_end()
	return out + template.substr(at)

const RU := {
	# Screen
	"Menu": "Меню", "Shop": "Лавка", "Players · %d": "Игроки · %d", "All boards": "Все поля",
	"Damage": "Урон", "Alliances": "Союзы", "Artifacts and spells": "Артефакты и заклинания",
	"Choose a spell or artifact": "Выберите заклинание или артефакт", "Resume": "Продолжить",
	"Undo the last action": "Отменить последнее действие",
	"Take back the last purchase, sale or move of this preparation. Shop refreshes are not refunded.": "Отменить последнюю покупку, продажу или перестановку в этой подготовке. Обновления лавки не возвращаются.",
	"Leave (the game is saved)": "Выйти (игра сохранится)", "Concede and end the game": "Сдаться и закончить игру",
	"Watch the other boards": "Смотреть другие поля", "Return to the main menu": "Вернуться в главное меню",
	"Evolution!": "Эволюция!", "Preparing": "Подготовка", "Battle in %ds": "Бой через %d с", "Battle": "Бой",
	"Round over": "Раунд окончен", "Tournament over": "Турнир окончен", "Battle!": "В бой!",
	"Victory": "Победа", "Draw": "Ничья", "Defeat": "Поражение",
	"You finished in place %d of %d": "Вы заняли %d место из %d",
	"%s is out of the tournament (place %d).": "%s выбывает из турнира (%d место).",
	"Locked": "Закреплено", "Lock": "Закрепить", "Refresh": "Обновить", "Level": "Уровень",
	"XP %d/%d · ◈ %d": "Опыт %d/%d · ◈ %d", "Maximum": "Максимум", "ether": "эфира",
	"Income +%d (interest %d)": "Доход +%d (проценты %d)", "Ready": "Готов", "Waiting…": "Ожидание…",
	"Start battle": "Начать бой", "Round %d": "Раунд %d", "Neutral round: wild creatures": "Нейтральный раунд: дикие существа",
	"Opponent: %s (copy)": "Противник: %s (копия)", "Opponent: %s": "Противник: %s", "Speed ×%d": "Скорость ×%d",
	"Army %d/%d": "Армия %d/%d", "Reserves %d/%d": "Резерв %d/%d",
	"Victory! You won the tournament.": "Победа! Вы выиграли турнир.", "Watch this board": "Смотреть это поле",
	"Tier %d": "Уровень %d", "Carried by %s": "Носит: %s", "Click, then click a creature to give it, or drag it onto one.": "Нажмите, затем выберите существо, чтобы отдать ему, или перетащите на него.",
	"Health %d · Attack %d · Defense %d": "Здоровье %d · Атака %d · Защита %d",
	"Attack every %.1f s · Original %d/%d": "Удар каждые %.1f с · В оригинале %d/%d",
	"Regeneration (%d)": "Регенерация (%d)", "Sell for ◈ %d": "Продать за ◈ %d",
	"Deploy at least one creature before starting.": "Перед боем выставьте хотя бы одно существо.",
	"Click a board to watch it. Tab closes the overview.": "Нажмите на поле, чтобы смотреть его. Tab закрывает обзор.",
	"Melee": "Ближний бой", "Ranged": "Дальний бой", "Red": "Хаоты", "Blue": "Кинеты", "Green": "Виталы", "Black": "Синтеты", "White": "Бесцветные",
	"Flying": "Полёт", "First strike": "Первый удар", "Trample": "Прорыв", "Bloodthirsty": "Кровожадность", "Tireless": "Неутомимость",
	"Vampire": "Вампиризм", "Evasive": "Неуловимость", "Unblockable": "Неблокируемость", "Breaks enchantments": "Снимает чары",
	"Guard": "Стража", "Lazy": "Медлительность", "Poisonous": "Яд", "Swift": "Стремительность", "Ether protection": "Защита эфира",
	"Magic screen": "Магический экран", "Colorless": "Бесцветный", "Wall": "Стена",
	# Lobby
	"Autochess": "Автошахматы", "Nine heroes, one pool of creatures, real-time battles.": "Девять героев, общий запас существ, бои в реальном времени.",
	"Choose your hero": "Выберите героя", "New tournament": "Новый турнир", "Continue tournament": "Продолжить турнир",
	"Host online": "Создать сетевую игру", "Join online": "Подключиться", "Back": "Назад", "Address": "Адрес", "Name": "Имя",
	"Start": "Начать", "Players": "Игроки", "Computer": "Компьютер", "Waiting for players… %d joined.": "Ожидание игроков… подключилось: %d.",
	"Connecting…": "Подключение…", "The connection was lost.": "Соединение потеряно.", "Could not host on port %d.": "Не удалось открыть порт %d.",
	"Could not connect.": "Не удалось подключиться.", "Waiting for the host to start.": "Ожидание начала игры.", "Waiting for the current battle to end…": "Ожидание конца текущего боя…",
	"The game differs from the host's. Use the same Etherlords II installation.": "Игра отличается от игры ведущего. Нужна та же установка Etherlords II.",
	"Empty seats are taken by computer heroes.": "Свободные места займут компьютерные герои.",
	"Hero": "Герой", "The saved tournament could not be read.": "Не удалось прочитать сохранённый турнир.",
	"The game has already started.": "Игра уже началась.",
	"This player has already joined the tournament.": "Этот игрок уже в турнире.",
	"This player has joined again from another connection.": "Этот игрок снова подключился с другого соединения.",
	"The battles on this machine ended differently from the host's. The host's results count.": "Бои на этом компьютере закончились иначе, чем у ведущего. Засчитываются итоги ведущего.",
	"The tournament is full.": "В турнире нет свободных мест.",
	"%s rejoined the game.": "%s вернулся в игру.",
	"The connection was lost. Join the host again to take your hero back.": "Соединение потеряно. Подключитесь к хозяину снова, чтобы вернуть своего героя.",
	# Alliances
	"Chaots": "Хаоты", "Kinets": "Кинеты", "Vitals": "Виталы", "Synthets": "Синтеты", "Flyers": "Летающие",
	"Chaot members deal 10/20/30% more attack damage at 2/4/6 different Chaot lines.": "Хаоты наносят на 10/20/30% больше урона при 2/4/6 разных линиях Хаотов.",
	"Kinet members recharge abilities 20/40% faster and attack 10/20% faster at 2/4 different Kinet lines.": "Кинеты перезаряжают способности на 20/40% и атакуют на 10/20% быстрее при 2/4 разных линиях Кинетов.",
	"Vital members regenerate 1/2% of their health every second at 2/4 different Vital lines.": "Виталы восстанавливают 1/2% здоровья в секунду при 2/4 разных линиях Виталов.",
	"Synthet members gain 3/6 defense at 2/4 different Synthet lines.": "Синтеты получают +3/6 защиты при 2/4 разных линиях Синтетов.",
	"Flying members evade 15/30% of attacks from creatures that cannot fly at 2/4 different flying lines.": "Летающие уклоняются от 15/30% атак нелетающих существ при 2/4 разных летающих линиях.",
	"First strike members deal 30/60% more damage with their opening blow on each enemy at 2/4 different lines.": "Существа с первым ударом наносят на 30/60% больше урона первым ударом по каждому врагу при 2/4 разных линиях.",
	"No bonus yet.": "Бонуса пока нет.", "+%d%% attack damage": "+%d%% урона", "+%d%% recharge, +%d%% attack speed": "+%d%% перезарядки, +%d%% скорости атаки",
	"%d%% health per second": "%d%% здоровья в секунду", "+%d defense": "+%d защиты", "%d%% evasion against ground attacks": "%d%% уклонения от наземных атак",
	"+%d%% opening blow": "+%d%% к первому удару",
	# Artifacts
	"+%d health.": "+%d здоровья.", "%d health.": "%d здоровья.", "+%d attack damage.": "+%d урона.", "+%d defense.": "+%d защиты.",
	"+%d%% attack speed.": "+%d%% скорости атаки.", "Regenerates %d%% health per second.": "Восстанавливает %d%% здоровья в секунду.",
	"Poison: hits deal %d%% more damage over 3 s.": "Яд: удары наносят ещё %d%% урона за 3 с.",
	"Venom: a struck enemy still below %d%% health 4 s later dies (not 3-star or 5-cost).": "Смертельный яд: раненый враг, у которого через 4 с меньше %d%% здоровья, погибает (кроме трёхзвёздных и стоимостью 5).",
	"Vampire: attacks restore %d%% of the damage dealt.": "Вампиризм: атаки восстанавливают %d%% нанесённого урона.",
	"Breaks enchantments: hits remove the target's bonuses.": "Снимает чары: удары убирают бонусы цели.",
	"Below 40%% health: heals %d%% of its health once.": "Ниже 40%% здоровья: один раз лечит %d%% здоровья.",
	"Every %d hits: %d damage to another enemy within 4 m.": "Каждые %d удара: %d урона другому врагу в пределах 4 м.",
	"Ether protection prevents direct targeting by enemy abilities and artifacts.": "Защита эфира не даёт прицельным вражеским способностям и артефактам выбрать носителя целью.",
	"Unblockable: goes for the enemy back line.": "Неблокируемость: идёт к задней линии врага.",
	"For the first %d s: +%d%% attack and a %d-point shield.": "Первые %d с: +%d%% атаки и щит на %d.",
	"First strike.": "Первый удар.", "Takes %d%% less damage from abilities.": "Получает на %d%% меньше урона от способностей.",
	"Melee attackers take %d damage.": "Атакующие вблизи получают %d урона.", "Reflects %d%% of ability damage.": "Отражает %d%% урона от способностей.",
	"Every %d s: %d damage to its target and %d to every other enemy.": "Каждые %d с: %d урона цели и %d каждому другому врагу.",
	"Every %d s: %d fire damage to its target.": "Каждые %d с: %d урона огнём цели.",
	"Allies within %d m regenerate %d%% health per second.": "Союзники в пределах %d м восстанавливают %d%% здоровья в секунду.",
	"At the bell, allies within %d m gain %d%% attack and health.": "В начале боя союзники в пределах %d м получают %d%% атаки и здоровья.",
	"At the bell, it and allies within %d m gain a %d-point shield.": "В начале боя он и союзники в пределах %d м получают щит на %d.",
	"On death, a Konung rises with %d%% of its health.": "После гибели появляется конунг с %d%% его здоровья.",
	"Returns once after death with %d%% health.": "Один раз возвращается после гибели с %d%% здоровья.",
	"Below half health: enemies within %d m cannot attack for %.1f s. Once.": "Ниже половины здоровья: враги в пределах %d м не могут атаковать %.1f с. Один раз.",
	"+%d%% attack and health. Each other allied recruit line adds %d%%, up to %d lines.": "+%d%% атаки и здоровья. Каждая другая линия союзных существ даёт ещё %d%%, максимум за %d линии.",
	"Fury: +%d%% attack, %d%% health.": "Ярость: +%d%% атаки, %d%% здоровья.",
	"Once: takes control of an enemy below %d%% health.": "Один раз: подчиняет врага, у которого меньше %d%% здоровья.",
	"Hits have a %d%% chance to paralyse for %.1f s.": "Удары с шансом %d%% парализуют на %.1f с.",
	"At the bell, every ally gains %d%% attack and health.": "В начале боя каждый союзник получает %d%% атаки и здоровья.",
	# Abilities
	"Aura of death: %d damage to every creature when it enters and when it dies.": "Аура смерти: %d урона каждому существу в начале боя и при его гибели.",
	"%s gain %s at the start of battle.": "%s в начале боя получают %s.", "+%d%% attack": "+%d%% атаки", "+%d%% health": "+%d%% здоровья",
	"+%d%% attack speed": "+%d%% скорости атаки", "+%d%% ability recharge speed": "+%d%% скорости перезарядки способностей",
	"back-line targeting": "приоритет задней линии",
	"Bloodsucker: each hit adds %d%% attack.": "Кровосос: каждый удар добавляет %d%% атаки.",
	"Breath: %d damage to every %s enemy.": "Дыхание: %d урона каждому врагу (%s).", "flying": "летающему", "ground": "наземному",
	"Burn: wounded enemies cannot regenerate for %d s.": "Ожог: раненые враги не восстанавливаются %d с.",
	"Corpse eater: heals %d%% when a creature dies nearby.": "Пожиратель трупов: лечится на %d%%, когда рядом гибнет существо.",
	"Executes an enemy of tier 4 or lower at %d%% health or less. Otherwise deals %d damage.": "Уничтожает врага до 4 ранга включительно, если у него %d%% здоровья или меньше. Иначе наносит %d урона.",
	"Ether thief: %d damage; the target cannot use abilities for %d s.": "Похититель эфира: %d урона; цель не может применять способности %d с.",
	"Fright: stops %s for %.1f s.": "Страх: останавливает (%s) на %.1f с.", "its target": "свою цель",
	"enemies fighting in melee": "врагов в ближнем бою",
	"Fright stuns enemies within %.1f m of its target for %.1f s.": "Страх оглушает врагов в радиусе %.1f м от цели на %.1f с.",
	"Fatalist: falls if no enemy wounds it for %d s.": "Фаталист: гибнет, если враги не ранят его %d с.",
	"Burning spores: as it dies, it deals %d damage to the nearest enemy in reach.": "Жгучие споры: погибая, наносит %d урона ближайшему врагу в пределах досягаемости.",
	"Parasite: loses health over time.": "Паразит: со временем теряет здоровье.",
	"Piercing gaze: %d damage and removes the target's bonuses.": "Пронзающий взгляд: %d урона и снятие бонусов цели.",
	"Poisonous bite: hits reduce the target's attack by %d%%.": "Ядовитый укус: удары снижают атаку цели на %d%%.",
	"%s attack %d%% faster for %d s.": "%s атакуют на %d%% быстрее %d с.",
	"Returns a fallen ally of tier %d or lower with %d%% health.": "Возвращает павшего союзника до %d ранга включительно с %d%% здоровья.",
	"Returns a fallen ally with %d%% health.": "Возвращает павшего союзника с %d%% здоровья.",
	"Rises from the dead once after %d creatures fall.": "Один раз восстаёт из мёртвых после гибели %d существ.",
	"Robber: hits stop the target's abilities for %d s.": "Грабитель: удары блокируют способности цели на %d с.",
	"Snake venom: hits deal %d%% more damage over %d s.": "Змеиный яд: удары наносят ещё %d%% урона за %d с.",
	"Strike: %d damage to %s.": "Удар: %d урона (%s).", "the farthest enemy": "самому дальнему врагу", "the toughest enemy": "самому крепкому врагу",
	"an attacking enemy": "атакующему врагу",
	"Taste of blood deals %d damage and heals for the health lost.": "Вкус крови наносит %d урона и восстанавливает столько здоровья, сколько потеряла цель.",
	"Venom: a struck enemy still below %d%% health %d s later dies (not 3-star or 5-cost creatures).": "Смертельный яд: если у раненого врага меньше %d%% здоровья спустя %d с, он погибает (кроме трёхзвёздных и стоимостью 5).",
	"All allies": "Все союзники", "Melee allies": "Союзники ближнего боя",
	"Ranged allies": "Союзники дальнего боя", "Flying allies": "Летающие союзники",
	"enemy single-target abilities and artifacts cannot select it": "вражеские способности и артефакты с одной целью не могут выбрать его",
	"blocks area abilities, poison and on-hit debuffs": "блокирует массовые способности, яд и ослабления от ударов",
	# Errors
	"Army full. Level up or withdraw a creature.": "Армия заполнена. Повысьте уровень или уберите существо.",
	"Arrange your army between battles.": "Расставляйте армию между боями.", "Change artifacts between battles.": "Меняйте артефакты между боями.",
	"Choose a creature from your army.": "Выберите существо из своей армии.", "Choose a reserve slot.": "Выберите место в резерве.",
	"Choose an artifact.": "Выберите артефакт.", "Choose an empty reserve slot.": "Выберите свободное место в резерве.",
	"Choose artifacts between battles.": "Выбирайте артефакты между боями.", "Choose one of the offered artifacts.": "Выберите один из предложенных артефактов.",
	"Deploy inside your half of the battlefield.": "Выставляйте существ на своей половине поля.",
	"Leave more space between creatures.": "Оставьте больше места между существами.", "Not enough ether.": "Недостаточно эфира.",
	"Only reserves can be sold during battle.": "Во время боя можно продавать только резерв.",
	"Recruit a creature before spending the rest of your ether.": "Наймите существо, прежде чем тратить остаток эфира.",
	"Reserves full. Deploy or sell a creature first.": "Резерв заполнен. Сначала выставьте или продайте существо.",
	"Another player has taken that creature. It cannot be brought back.": "Это существо уже забрал другой игрок. Вернуть его нельзя.",
	"Reserves full. Deploy, evolve or sell a creature first.": "Резерв заполнен. Сначала выставьте, улучшите или продайте существо.",
	"Select a reserve, then one of your deployed creatures to swap them.": "Выберите существо из резерва, затем выставленное, чтобы поменять их.",
	"This offer has already been recruited.": "Это существо уже нанято.", "Unknown action.": "Неизвестное действие.",
	"Unlock an offer before refreshing.": "Открепите предложение перед обновлением.", "Wait for the next round.": "Дождитесь следующего раунда.",
	"You have left the tournament.": "Вы выбыли из турнира.", "Your army is at full strength.": "Армия уже максимального уровня.",
	# Interface after the evolution and round notices
	"%d health lost": "Потеряно здоровья: %d", "+%d base": "+%d основа", "+%d interest": "+%d проценты", "+%d streak": "+%d серия", "+%d victory": "+%d победа",
	"Attack %d → %d": "Атака %d → %d", "Health %d → %d": "Здоровье %d → %d", "Attack every %.1f s": "Атака раз в %.1f с",
	"Battle begins": "Бой начинается", "Choose a creature to carry %s.": "Выберите существо, которое понесёт %s.", "%s returns to your artifacts.": "%s возвращается к вашим артефактам.", "flies; enemies cannot dodge its blows": "летает; от его ударов нельзя увернуться", "its first blow on each enemy lands at once and delays that enemy's swing": "первый удар по каждому врагу наносится сразу и сбивает его замах", "a killing blow carries on into the next enemy": "добивающий удар переходит на следующего врага", "attacks 10% faster and keeps hitting its target until it falls": "атакует на 10% быстрее и бьёт цель, пока она не падёт", "attacks 5% faster and uses abilities without pausing": "атакует на 5% быстрее и применяет способности без паузы", "heals a quarter of the damage it deals": "лечится на четверть нанесённого урона", "slips past the front line to reach archers and casters": "проходит мимо передней линии к стрелкам и магам", "each blow removes the target's enchantments": "каждый удар снимает с цели заклинания", "+15% damage for each ally attacking the same enemy, up to two": "+15% урона за каждого союзника, атакующего ту же цель (до двух)", "attacks 45% slower but hits 45% harder": "атакует на 45% медленнее, но бьёт на 45% сильнее", "hits poison the target for a third of the blow again over 3 s": "удары отравляют цель: ещё треть урона удара за 3 с", "moves faster and uses its first ability sooner": "двигается быстрее и раньше применяет первую способность", "holds its place and strikes only an enemy beside it that has just struck it": "стоит на месте и бьёт только врага рядом, который только что её ударил",
	"takes 25% less damage from abilities and artifacts": "получает на 25% меньше урона от способностей и артефактов", "recovers health after two seconds without taking damage": "восстанавливает здоровье, если 2 секунды не получает урона",
	"Click a board to watch it.": "Щёлкните поле, чтобы смотреть его.", "Your board": "Ваше поле", "Empty item slot": "Нет предмета",
	"Evolved": "Эволюция", "Income +%d": "Доход +%d", "Leave the online game": "Покинуть сетевую игру", "Level %d": "Уровень %d",
	"Shop odds": "Шансы найма", "Cost": "Цена", "Gain %d XP for ◈ %d": "Получить %d опыта за ◈ %d",
	"Give it to a creature from the artifact list on the left.": "Отдайте его существу из списка артефактов слева.",
	"Max level": "Макс. уровень", "Neutral round": "Нейтральный раунд", "Out": "Выбыл", "Owned: %d": "Есть: %d",
	"Recruit your first creature.": "Наймите первое существо.", "Recruited": "Нанято",
	"Refresh unlocked offers. Locked offers stay.": "Обновить незакреплённые предложения. Закреплённые останутся.", "Refresh · ◈ %d": "Обновить · ◈ %d",
	"Regeneration": "Регенерация", "Shared pool: %d/%d left": "Общий запас: осталось %d/%d",
	"The highlighted shop copies complete an evolution.": "Подсвеченные предложения завершают эволюцию.",
	"Tier %d · ◈ %d": "Ранг %d · ◈ %d", "XP %d/%d": "Опыт %d/%d", "◈ %d in total": "Всего ◈ %d",
	# Landing and online page
	"Connected. Waiting for the host to start the game.": "Подключено. Ждём, пока хозяин начнёт игру.", "Continue · round %d": "Продолжить · раунд %d",
	"Create a tournament and share your address with friends.": "Создайте турнир и сообщите друзьям свой адрес.",
	"Enter a friend's address and compete with your own army.": "Введите адрес друга и сражайтесь своей армией.",
	"Enter a whole number for the seed.": "Введите целое число для зерна.", "Enter the host's address.": "Введите адрес хозяина.",
	"Face eight other heroes. The last hero standing wins.": "Сразитесь с восемью героями. Побеждает последний оставшийся.",
	"Friends join with:": "Друзья подключаются по адресу:", "Host": "Создать", "Join": "Подключиться", "Leave": "Выйти", "Mode": "Режим", "Expedition": "Экспедиция",
	"Host or join a nine-hero tournament. Computers fill empty seats.": "Создайте турнир на девять героев или подключитесь к нему. Пустые места займёт компьютер.",
	"Host's address": "Адрес хозяина", "No network address found.": "Сетевой адрес не найден.", "Online autochess": "Автошахматы по сети",
	"Online room": "Комната в сети", "Direct address": "Прямой адрес", "Room code": "Код комнаты", "Room code:": "Код комнаты:", "Copy code": "Скопировать код",
	"Meet through the Demiurges server with a room code. No ports to open.": "Встреча через сервер Demiurges по коду комнаты. Открывать порты не нужно.",
	"Connect straight to the host's address. The host may need to open a UDP port.": "Прямое подключение по адресу хозяина. Хозяину может понадобиться открыть UDP-порт.",
	"Enter the room code your host shared.": "Введите код комнаты, который сообщил хозяин.",
	"Create a tournament and share its room code with friends.": "Создайте турнир и сообщите друзьям код комнаты.",
	"Could not open the room.": "Не удалось открыть комнату.", "Enter the 6-letter room code.": "Введите код комнаты из 6 знаков.",
	"Lost the connection to the online room.": "Связь с комнатой потеряна.",
	"Could not reach the room. Check the code.": "Не удалось подключиться к комнате. Проверьте код.",
	"Optional: enter a whole number to replay the same shops and opponents.": "Необязательно: целое число, чтобы повторить те же лавки и соперников.",
	"Play online": "Игра по сети", "Players: %d / %d": "Игроки: %d / %d", "Port": "Порт", "Random seed": "Случайное зерно",
	"Recruit creatures from the shared pool and collect three copies to evolve them.": "Нанимайте существ из общего запаса и собирайте по три копии, чтобы они эволюционировали.",
	"Recruit your army": "Наберите армию", "Resume with the same army and shop.": "Продолжить с той же армией и лавкой.", "Set seed": "Задать зерно",
	"Start game": "Начать игру", "Start hosting": "Создать игру", "Starting ether: %d": "Эфир в начале: %d",
	"Start with %d health. Fight neutral creatures in rounds 1–3 and every fifth round, and other heroes in between.": "В начале %d здоровья. В раундах 1–3 и каждом пятом — бой с нейтральными существами, в остальных — с другими героями.",
	"Starts a new tournament; the saved one is replaced.": "Начинает новый турнир; сохранённый будет заменён.",
	"Your hero represents you on the board and picks the battlefield. It does not change your army.": "Герой представляет вас на поле и выбирает место битвы. На армию он не влияет.",
	"Your name": "Ваше имя", "e.g. 192.168.1.20:%d": "например, 192.168.1.20:%d",
	"A journey across the map, battle after battle.": "Путешествие по карте, бой за боем.",
	"Attack": "Атака", "Attack every": "Атака раз в", "Defense": "Защита", "Health": "Здоровье", "Sell for %d gold": "Продать за %d золота", "%d gold": "%d золота",
	"Loading…": "Загрузка…", "Decoding textures…": "Распаковка текстур…", "Loading battlefields…": "Загрузка полей боя…", "Loading heroes…": "Загрузка героев…",
	"Loading creatures…": "Загрузка существ…", "Preparing creature figures…": "Подготовка фигур существ…", "Preparing portraits…": "Подготовка портретов…", "s": "с",
	# Four Thrones
	"The pace of the war. P pauses it.": "Скорость войны. P — пауза.",
	"The steady income, more while you hold the Heart of Ether in the middle. Kills bring more: the stronger their owner, the more.": "Постоянный доход; он больше, пока вы держите Сердце Эфира в центре. Убийства приносят больше: чем сильнее хозяин существ, тем дороже они стоят.",
	"New offers now (R). They also change with every wave.": "Новые предложения сразу (R). Они меняются и с каждой волной.",
	"An artifact for one place": "Артефакт для одного места",
	"Four Thrones": "Четыре трона", "Four Thrones (beta)": "Четыре трона (бета)", "Tournament": "Турнир",
	"You lead the race of this hero. The hero rides out at your word, leaps down to fight and grows with every battle.": "Вы ведёте расу этого героя. Герой выезжает по вашему слову, спешивается для боя и растёт с каждой битвой.",
	"Playing the war up to where you left it…": "Война повторяется до места, где вы остановились…",
	"Building the island…": "Постройка острова…",
	"Storm (F): hurts and stuns the enemies round a point near one of your buildings.": "Буря (F): ранит и оглушает врагов вокруг точки рядом с вашей постройкой.",
	"Mending (G): gives a building of yours back a quarter of its health.": "Починка (G): возвращает вашей постройке четверть здоровья.",
	"Wave %d": "Волна %d",
	"This saved war belongs to an older version and cannot go on.": "Эта война сохранена в старой версии, её нельзя продолжить.",
	"You": "Вы",
	"The Pale": "Бледные",
	"Send the middle road against this player.": "Направить среднюю дорогу против этого игрока.",
	"The castle's health, the army's worth in gold, and the barracks that stand. Click to look there.": "Здоровье замка, цена армии в золоте и уцелевшие казармы. Нажмите, чтобы посмотреть туда.",
	"Click to ride along (H). The arrows send the hero down a road.": "Нажмите, чтобы следовать за героем (H). Стрелки посылают его по дороге.",
	"Call a hero": "Призвать героя",
	"Call a second hero": "Призвать второго героя",
	"Fights close and bears more.": "Бьётся вблизи и выдерживает больше.",
	"Fights from a distance.": "Сражается издали.",
	"%s: the next waves bring them.": "%s: придут со следующими волнами.",
	"The castle has no mana.": "У замка нет маны.",
	"Choose a place near one of your buildings.": "Выберите место рядом с вашей постройкой.",
	"Choose a building of yours.": "Выберите свою постройку.",
	"The hero waits in the castle: send it down a road.": "Герой ждёт в замке: пошлите его по дороге.",
	"The tower aims at %s.": "Цель башни: %s.",
	"A barracks has fallen": "Казарма пала",
	"%s: you get %d gold to rebuild. Its ruins still send half a wave.": "%s: вы получаете %d золота на восстановление. Руины ещё посылают половину волны.",
	"%s has lost a barracks.": "%s теряет казарму.",
	"%s is out of the war": "%s выбывает из войны",
	"The castle burned down.": "Замок сгорел.",
	"Your castle is under attack!": "Ваш замок атакован!",
	"The Pale come out of the Heart": "Бледные выходят из Сердца",
	"They march on whoever holds it, or on the strongest.": "Они идут на того, кто его держит, или на сильнейшего.",
	"the blaze": "пожар",
	"dusk": "сумерки",
	"+%.1f a second": "+%.1f в секунду",
	"rides": "в пути",
	"rests": "отдых",
	"ready": "готов",
	"Now choose the place that carries it.": "Теперь выберите место, которое его понесёт.",
	"Choose one, then a place in a barracks: everyone it sends carries the artifact.": "Выберите один, затем место в казарме: артефакт получит каждый, кто оттуда выйдет.",
	"Castle": "Замок",
	"Barracks": "Казарма",
	"Tower": "Башня",
	"A wall stands guard before the barracks you give it to, and does not come again with the waves.": "Стена охраняет казарму, для которой куплена, и не приходит снова с волнами.",
	"Choose two gifts for this war": "Выберите два дара на эту войну",
	"Take them": "Взять",
	"Be the last whose castle stands.": "Пусть последним устоит ваш замок.",
	"Choose a hero": "Выберите героя",
	"Choose a second hero": "Выберите второго героя",
	"Your castle has fallen": "Ваш замок пал",
	"The island is yours": "Остров ваш",
	"%s has won the war": "Победитель войны: %s",
	"The war lasted %s.": "Война длилась %s.",
	"Watch the war go on": "Смотреть дальше",
	"Four Thrones online": "Четыре трона по сети",
	"Two, three or four people at one war. Computers lead the castles nobody takes.": "Два, три или четыре человека в одной войне. Свободные замки ведут компьютеры.",
	"Open a room and share its code with friends.": "Откройте комнату и сообщите друзьям её код.",
	"Open a room and share your address with friends.": "Откройте комнату и сообщите друзьям свой адрес.",
	"Enter the address of your host.": "Введите адрес того, кто открыл комнату.",
	"Play with friends": "Играть с друзьями",
	"%s paused the war.": "%s ставит войну на паузу.",
	"%s lets the war go on.": "%s снимает паузу.",
	"%s set the pace to ×%d.": "%s меняет скорость на ×%d.",
	"You lead your side again.": "Вы снова ведёте свою сторону.",
	"%s is back.": "%s снова в игре.",
	"%s has left. The computer leads on.": "%s выходит из игры. Дальше ведёт компьютер.",
	"The war together is over": "Общая война окончена",
	"You can go on against computers. If only the line broke, leave and join the same room again.": "Можно продолжить против компьютеров. Если прервалась только связь, выйдите и снова войдите в ту же комнату.",
	"Go on against computers": "Продолжить против компьютеров",
	"You are ready": "Вы готовы", "The war begins": "Война начинается",
	"The war begins once every person is ready (Enter).": "Война начнётся, когда будут готовы все люди (Enter).",
	"The war waits for you. Buy creatures and place them first.": "Война ждёт вас. Сначала купите существ и расставьте их.",
	"Not ready yet: %s": "Ещё не готовы: %s", "%s (loading)": "%s (загружается)",
	"Leave (ends the war for everybody)": "Выйти (война закончится для всех)",
	"Leave (the computer leads on)": "Выйти (дальше поведёт компьютер)",
	"Playing the war up to where it stands…": "Догоняем войну…",
	"All four castles are taken.": "Все четыре замка заняты.",
	"This player has already joined the war.": "Этот игрок уже в комнате.",
	"Another player leads this race. Choose a hero of another.": "Эту расу уже ведёт другой игрок. Выберите героя другой расы.",
	"The war has already begun.": "Война уже началась.",
	"The host has left, or the connection was lost.": "Хозяин комнаты вышел, или связь прервалась.",
	"This machine's war went another way than the host's. The computer leads your side on.": "Война на этом компьютере разошлась с войной хозяина. Вашу сторону дальше ведёт компьютер.",
	"This room plays Four Thrones. Choose it at the top first.": "В этой комнате играют в «Четыре трона». Сначала выберите этот режим вверху.",
	"This room plays the tournament. Choose it at the top first.": "В этой комнате играют турнир. Сначала выберите этот режим вверху.",
	"Leave the war": "Покинуть войну",
	"Paused": "Пауза",
	"A free place for another line.": "Свободное место для нового вида.",
	"Rebuild": "Отстроить",
	"In ruins: only half of its places send creatures. It can rise again when no enemy is near.": "В руинах: существ посылает только половина мест. Казарму можно отстроить, когда рядом нет врагов.",
	"The tower of this road shoots at whoever comes near.": "Башня этой дороги стреляет по всем, кто подойдёт.",
	"Walls %d/%d": "Стены %d/%d",
	"Four castles, three roads each, waves that never stop. Fill your barracks, send your hero and be the last one standing. About 25 minutes.": "Четыре замка, по три дороги от каждого и волны без конца. Наполняйте казармы, посылайте героя и устойте последним. Около 25 минут.",
	"Continue the war · wave %d": "Продолжить войну · волна %d",
	"Start a war": "Начать войну",
	"You against three computers. Your hero decides the race you lead.": "Вы против трёх компьютеров. Герой определяет вашу расу.",
	"Starts a new war; the saved one is replaced.": "Начинает новую войну; сохранённая будет заменена.",
	"The saved war could not be read.": "Не удалось прочитать сохранённую войну.",
	"Left road": "Левая дорога",
	"Middle road": "Средняя дорога",
	"Right road": "Правая дорога",
	"Urges allies on: they attack faster for a while.": "Воодушевляет союзников: они какое-то время атакуют быстрее.",
	"Strikes all enemies near at once.": "Бьёт сразу всех врагов рядом.",
	"A heavy bolt against one enemy from afar.": "Мощный удар издали по одному врагу.",
	"Stuns enemies.": "Оглушает врагов.",
	"Raises a fallen creature of yours again.": "Поднимает ваше павшее существо.",
	"Breaks an enemy's enchantments and hurts it.": "Снимает чары с врага и ранит его.",
	"Draws life from an enemy.": "Вытягивает жизнь из врага.",
	"Poisons with every blow; the weakened die of it.": "Отравляет каждым ударом; ослабевшие от этого гибнут.",
	"Silences an enemy, so that it cannot use its abilities.": "Заставляет врага умолкнуть: он не может применять способности.",
	"Finishes off enemies that are almost beaten.": "Добивает почти побеждённых врагов.",
	"Dusk": "Сумерки",
	"The castles' armour and guns grow weaker from now on.": "Броня и орудия замков теперь слабеют.",
	"The blaze": "Пожар",
	"Every castle that still stands begins to burn.": "Все уцелевшие замки начинают гореть.",
	"Kills": "Убийства",
	"Gold": "Золото", "Not enough gold.": "Недостаточно золота.",
	"Lost barracks": "Потеряно казарм",
	"Castle fell": "Замок пал",
	"Cheap levies": "Дешёвый набор",
	"Creatures of price 1 and 2 cost 18% less.": "Существа ценой 1 и 2 дешевле на 18%.",
	"Vanguard": "Авангард",
	"Creatures of your middle barracks have 15% more health and attack.": "У существ средней казармы на 15% больше здоровья и атаки.",
	"Firstborn": "Первенцы",
	"The first creature you place in each barracks begins in its second form.": "Первое существо, которое вы поселите в каждой казарме, сразу во второй форме.",
	"Companion": "Соратник",
	"Your first hero joins you for nothing, and your heroes ride out for 50% less.": "Первый герой приходит к вам даром, а выезд героев дешевле на 50%.",
	"Treasury": "Казна",
	"Your steady income is 30% higher.": "Ваш постоянный доход выше на 30%.",
	"Masons": "Каменщики",
	"Your castle, barracks and towers have 75% more health.": "У замка, казарм и башен на 75% больше здоровья.",
	"Traders": "Торговцы",
	"The shop shows you eight creatures instead of five, and a new look costs 75% less.": "В лавке восемь существ вместо пяти, а обновление дешевле на 75%.",
	"Wide halls": "Просторные залы",
	"Plunder": "Грабёж",
	"The reserve is full.": "Резерв полон.",
	"A wall guards a barracks and takes no place in it.": "Стена охраняет казарму и не занимает в ней места.",
	"This line already stands in that barracks.": "Этот вид уже есть в той казарме.",
	"Now choose a barracks or one of its places.": "Теперь выберите казарму или место в ней.",
	"Sells the chosen creature for half its price (Delete).": "Продаёт выбранное существо за половину цены (Delete).",
	"Fatalist: falls after %d s of fighting creatures in which none wounds it.": "Фаталист: гибнет, если %d с сражается с существами и ни одно его не ранит.",
	"Kills bring you 16% more gold.": "Убийства приносят на 16% больше золота.",
	"Horde": "Орда",
	"Every twelfth wave brings each of your creatures twice.": "В каждой двенадцатой волне все ваши существа приходят вдвоём.",
	"Fury": "Ярость",
	"Your creatures attack 16% faster.": "Ваши существа атакуют на 16% быстрее.",
	"Strong wings": "Сильные крылья",
	"Your flying creatures have 17% more health and attack.": "У ваших летающих существ на 17% больше здоровья и атаки.",
	"Lords of storms": "Повелители бурь",
	"The castle's mana returns twice as fast, and it holds three.": "Мана замка восстанавливается вдвое быстрее, и её помещается три.",
	"Tailwind": "Попутный ветер",
	"Your creatures walk 25% faster and attack 17% faster.": "Ваши существа ходят на 25% быстрее и атакуют на 17% быстрее.",
	"Deep roots": "Глубокие корни",
	"Your creatures regain 1% of their health every second.": "Ваши существа каждую секунду восстанавливают 1% здоровья.",
	"Regrowth": "Возрождение",
	"A ruined barracks rises again by itself after 10 seconds, as soon as no enemy is near.": "Разрушенная казарма сама встаёт через 10 секунд, как только рядом нет врагов.",
	"Sages": "Мудрецы",
	"Your heroes learn 200% faster and rest half as long.": "Ваши герои учатся на 200% быстрее и отдыхают вдвое меньше.",
	"Plating": "Броня",
	"Your creatures have 8 more defense.": "У ваших существ защита больше на 8.",
	"Rams": "Тараны",
	"Your creatures deal 65% more damage to buildings.": "Ваши существа наносят постройкам на 65% больше урона.",
	"Salvage": "Переплавка",
	"Each of your creatures that falls returns 2% of its price.": "Каждое павшее ваше существо возвращает 2% своей цены.",
	"The war is over.": "Война окончена.",
	"No such barracks.": "Такой казармы нет.",
	"You have taken your gifts.": "Вы уже взяли свои дары.", "Choose your gifts first.": "Сначала выберите дары.",
	"Choose another gift.": "Выберите другой дар.",
	"This offer is gone.": "Этого предложения больше нет.",
	"The barracks is in ruins.": "Казарма в руинах.",
	"No room for another defender.": "Для ещё одного защитника нет места.",
	"No free place.": "Нет свободного места.",
	"This barracks is as large as it gets.": "Эту казарму больше не расширить.",
	"This tower is as strong as it gets.": "Эту башню больше не улучшить.",
	"Enemies are too near.": "Враги слишком близко.",
	"The barracks stands.": "Казарма стоит.",
	"Choose another player.": "Выберите другого игрока.",
	"There is no tower.": "Башни нет.",
	"Too far from your buildings.": "Слишком далеко от ваших построек.",
	"This gift is gone.": "Этого дара больше нет.",
	"Choose a creature.": "Выберите существо.",
	"Two heroes serve you already.": "Вам уже служат два героя.",
	"Choose another hero.": "Выберите другого героя.",
	"No such hero.": "Такого героя нет.",
	"The hero is resting.": "Герой отдыхает.",
	"Whoever holds this mine gets %.1f gold a second. Bring it down to take it.": "Кто владеет этим рудником, получает %.1f золота в секунду. Чтобы занять его, разрушьте его.",
	"This watchtower shoots at the enemies of whoever holds it. Bring it down to take it.": "Эта башня стреляет по врагам своего владельца. Чтобы занять её, разрушьте её.",
	"Out of this portal one of the Pale joins every wave of its owner's middle barracks. Bring it down to take it.": "Из этого портала к каждой волне средней казармы владельца выходит одно Бледное существо. Чтобы занять его, разрушьте его.",
	"Ruby mine": "Рубиновый рудник",
	"Watchtower": "Сторожевая башня",
	"Portal of the Pale": "Портал Бледных",
	"Defense %d": "Защита %d",
	"Attack %d every %.1f s": "Атака %d раз в %.1f с",
	"Next wave in %d s": "Волна через %d с",
	"Click to call it off. You get the whole price back.": "Щёлкните, чтобы отменить. Вся цена вернётся.",
	"Castle %s": "Замок %s",
	"done": "готово",
	"Level %d:": "Уровень %d:",
	"Now:": "Сейчас:",
	"Takes": "Займёт",
	"Ready: %s": "Готово: %s",
	"A hero rides down the road you choose, leaps from the saddle to fight with spells, and grows with every battle.": "Герой скачет по выбранной вами дороге, спешивается, чтобы сражаться заклинаниями, и растёт с каждой битвой.",
	"Raise the barracks": "Улучшить казарму",
	"One more place for another line of creatures, and %d more health.": "Ещё одно место для нового вида существ и на %d больше здоровья.",
	"Raise the tower": "Улучшить башню",
	"Build the tower anew": "Отстроить башню",
	"More health, attack and defense for the tower of this road.": "Больше здоровья, атаки и защиты для башни этой дороги.",
	"Raise the castle": "Улучшить замок",
	"More health and attack for the castle. Its second level opens levels 3 and 4 of every research, its third the fifth.": "Больше здоровья и атаки для замка. Второй уровень открывает 3-й и 4-й уровни всех исследований, третий — пятый.",
	"The castle is as strong as it gets.": "Сильнее замок уже не станет.",
	"Needs the castle at level %s.": "Нужен замок уровня %s.",
	"There is nothing more to learn here.": "Здесь больше нечего изучать.",
	"In ruins": "В руинах",
	"Raising a barracks a level costs 70% less.": "Улучшение казармы стоит на 70% меньше.",
	"Sharper weapons": "Острое оружие",
	"Your creatures have %s more attack.": "Атака ваших существ больше на %s.",
	"Harder armour": "Крепкая броня",
	"Your creatures have %s more defense.": "Защита ваших существ больше на %s.",
	"Stronger bodies": "Крепкие тела",
	"Your creatures have %s more health.": "Здоровье ваших существ больше на %s.",
	"Lore of heroes": "Мудрость героев",
	"Your heroes have %s more health, attack and spell power.": "Здоровье, атака и сила заклинаний ваших героев больше на %s.",
	"Gold veins": "Золотые жилы",
	"Your steady income is higher by %s gold a second.": "Постоянный доход больше на %s золота в секунду.",
	"Masonry": "Каменное дело",
	"Your castle, barracks and towers have %s more health, and the guns of castle and towers as much more attack.": "Здоровье замка, казарм и башен больше на %s, и на столько же — атака замка и башен.",
	"Frenzy": "Неистовство",
	"Your creatures attack %s faster.": "Ваши существа атакуют быстрее на %s.",
	"Gales": "Попутные бури",
	"Your creatures attack and walk %s faster.": "Ваши существа атакуют и ходят быстрее на %s.",
	"Living sap": "Живой сок",
	"Your creatures regain %s of their health every second.": "Ваши существа каждую секунду восстанавливают %s здоровья.",
	"Energy shields": "Энергетические щиты",
	"Your creatures set out with a shield of %s of their health.": "Ваши существа выходят со щитом в %s своего здоровья.",
	"When the count is over, the shop changes and a new wave begins. Every barracks has its own count over its roof.": "Когда отсчёт закончится, сменятся предложения и начнётся новая волна. У каждой казармы свой отсчёт над крышей.",
	"You have taken: %s.": "Вы заняли: %s.",
	"You have lost: %s.": "Вы потеряли: %s.",
	"Every wave of its barracks brings one. Three of them make the second form, nine the third; every three more make it stronger.": "Каждая волна казармы приводит одно такое существо. Три копии дают вторую форму, девять — третью; каждые три сверх того делают его сильнее.",
	"Buy creatures above, drag them onto a barracks, and click your buildings to see what they can do.": "Покупайте существ вверху, перетаскивайте их на казармы и щёлкайте по своим постройкам, чтобы узнать, что они могут.",
	"The castle must grow first.": "Сначала нужно улучшить замок.",
	"The castle has enough to do.": "У замка и так много дел.",
	"Nothing is being made here.": "Здесь ничего не строится.",
	"It is being built on already.": "Здесь уже идёт стройка.",
}
