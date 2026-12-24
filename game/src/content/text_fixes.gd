class_name ELTextFixes
extends RefCounted
## Corrections to original localization and to card and spell texts that
## disagree with the game rules. The player's own texts stay the source:
## each correction replaces a phrase of the English or Russian original when
## present, leaving other editions and re-worded texts alone.
##
## Each entry is [old phrase, new phrase]. An empty old phrase appends the new
## one, once.

const EL2_ALPHA_TITLE_KEY := "HrNmE2SynthetMainHero"
const EL2_ALPHA_TITLE_TYPO := 'Альфа-100 "Сталь"'

## Effects that the texts call "until end of turn" last until the end of the
## caster's opponent's turn: cast in the caster's own turn they also cover the
## opponent's whole next turn; cast while defending they end with that turn.
const _OPPONENT_TURN_EN := [["until end of turn", "until the end of the enemy hero's turn"], ["Until end of turn", "Until the end of the enemy hero's turn"]]
const _OPPONENT_TURN_RU := [["до конца хода", "до конца хода противника"]]

## Whose turn a lasting effect waits for (#491). A toxin strikes as the
## opponent's turn ends, a poison or venom as the poisoned hero's own does.
const _OWN_TURN_END := [["at the end of each turn", "at the end of each of his or her turns"], ["в конце каждого хода", "в конце каждого своего хода"],
	["à la fin de chaque tour", "à la fin de chacun de ses tours"]]
const _VENOM := [["at the beginning of his or her turn", "at the end of his or her turn"], ["в конце каждого хода", "в конце каждого своего хода"],
	["au début de son tour", "à la fin de son tour"], ["au début de chaque tour", "à la fin de chacun de ses tours"]]
const _WEAK_TOXIN := [["в начале каждого хода", "в начале каждого своего хода"], ["au début de chaque tour", "au début de chacun de ses tours"]]
const _STRONG_TOXIN := [["at the end of each turn", "at the end of each of the opponent's turns"], ["at the end of his or her turn", "at the end of the opponent's turn"],
	["в конце каждого хода", "в конце каждого хода противника"], ["à la fin de chaque tour", "à la fin de chaque tour de son adversaire"]]
const _GAS := [["at the end of each turn", "at the end of each of the enchanted hero's turns"], ["в конце каждого хода", "в конце каждого хода зачарованного героя"],
	["à la fin de chaque tour", "à la fin de chaque tour du héros enchanté"]]

const SHARED := {
	"WETXTt": _WEAK_TOXIN, "Ab265": _WEAK_TOXIN,
	"STTXTt": _STRONG_TOXIN, "Ab239": _STRONG_TOXIN,
	"ENVMTt": _OWN_TURN_END, "Ab76": _OWN_TURN_END,
	"ESWSTt": _VENOM, "ETRSTt": _VENOM, "Ab288": _VENOM,
	"SFGSTt": _GAS, "Ab210": _GAS,
	# It may answer an attack (#500).
	"CNBLTt": [["equal to sacrificed creature's toughness", "equal to sacrificed creature's toughness. This spell can be cast during block phase"],
		["в размере здоровья пожертвованного создания", "в размере здоровья пожертвованного создания. Это заклинание может использоваться в фазу защиты"],
		["égal à l'Endurance de la créature sacrifiée", "égal à l'Endurance de la créature sacrifiée. Ce sort peut être utilisé pendant la phase de blocage"]],
	# Unsummoned creatures return to their original owner, even when stolen.
	"UNSMTt": [["it's controller's hand", "its owner's hand"], ["its controller's hand", "its owner's hand"]],
	"LSUSTt": [["it's controller's hand", "its owner's hand"], ["its controller's hand", "its owner's hand"]],
	"GRUNTt": [["their controller's hand", "their owners' hands"]],
	# Either hero may be chosen.
	"NOISTt": [["Opponent discards 3 spells", "Target hero discards 3 spells"], ["Противник сбрасывает с руки 3", "Указанный герой сбрасывает с руки 3"]],
	# Its gaze may target the player's own creatures too.
	"BHWRTt": [["указанное создание противника, которое", "указанное создание, которое"]],
	# The damage comes at the end of each of the affected hero's own turns.
	"MDNSTt": [["at the end of each turn", "at the end of each of his or her turns"], ["в конце каждого хода", "в конце каждого своего хода"]],
	"IRRTTt": [["at the end of each turn", "at the end of each of his or her turns"], ["в конце каждого хода", "в конце каждого своего хода"]],
	"RDISTt": [
		["Controller of the enchanted creature is dealt 2 damage each turn.", "Controller of the enchanted creature suffers 2 damage at the end of each of his or her turns."],
		["Controller of the enchanted creature is dealt 2 damage each turn", "Controller of the enchanted creature suffers 2 damage at the end of each of his or her turns. Enchanted creature can't use abilities"],
		["Владелец зачарованного создания получает 2 ед. урона в конце каждого хода", "Владелец зачарованного создания получает 2 ед. урона в конце каждого своего хода. Зачарованное создание не может использовать свои способности"]],
	"TRSNTt": [["to that hero at the end of each turn", "to that hero at the end of each of his or her turns"], ["этому герою 1 ед. урона в конце каждого хода", "этому герою 1 ед. урона в конце каждого его хода"],
		["au début de chaque tour", "à la fin de chacun de ses tours"]],
	"SWSNTt": [["to that hero at the end of each turn", "to that hero at the end of each of his or her turns"], ["этому герою 1 ед. урона в конце каждого хода", "этому герою 1 ед. урона в конце каждого его хода"],
		["au début de chaque tour", "à la fin de chacun de ses tours"]],
	"FOGGTt": [["no combat damage this turn", "no combat damage until the end of the enemy hero's turn"], ["на текущем ходу", "до конца хода противника"]],
	"ASSTTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"FDBKTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"LNRDTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"ETCHTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"PLSLTt": _OPPONENT_TURN_EN + [["До конца хода", "До конца хода противника"]],
	"ORPLTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"ASLTTt": [["Until the end of turn,", "Until the end of the enemy hero's turn,"]] + _OPPONENT_TURN_RU,
	# Creature bonuses last until the end of a turn of the creature owner's opponent.
	"BLSSTt": [["until end of turn", "until the end of its owner's opponent's turn"], ["до конца хода", "до конца хода противника его владельца"]],
	"CMBNTt": [["until the end of turn", "until the end of its owner's opponent's turn"], ["до конца хода", "до конца хода противника его владельца"]],
	"ALSTTt": [["At the end of turn", "At the end of the opponent's turn"], ["В конце текущего хода", "В конце хода противника"]],
	# The wall's paralysis stops attacks rather than damage.
	"WLDTTt": [
		["prevent all combat damage dealt this turn", "creatures cannot attack until the end of the enemy hero's turn"],
		["делает невозможным причинение физического урона на текущем ходу", "делает невозможной атаку созданиями до конца хода противника"],
		["делает невозможной атаку созданиями )", "делает невозможной атаку созданиями до конца хода противника)"]],
	"EWLDTt": [["Prevent all combat damage dealt this turn", "Creatures cannot attack until the end of the enemy hero's turn"], ["До конца хода создания", "До конца хода противника создания"]],
	# The returned creature must cost exactly X.
	"SCBRTt": [["casting cost X or less", "casting cost X"], ["стоимостью вызова X или меньше", "стоимостью вызова X"]],
	# The target gets a permanent "no regeneration" mark first, so regenerating never saves it.
	"TWSTTt": [["where X is the power of the destroyed creature", "where X is the power of the destroyed creature. Regeneration cannot save the creature"],
		["где X – сила уничтоженного создания", "где X – сила уничтоженного создания. Регенерация не спасает создание"]],

	# --- Creatures ---
	# The bat flies (its table says so), but its text never mentions it.
	"VBATTt": [["Rest, pay 3 ether: drain", "Flying. Rest, pay 3 ether: drain"], ["Вкус крови (", "Летает. Вкус крови ("]],
	# Any damage since the end of the controller's previous turn saves a Velos.
	"SMVLTt": [["receives no damage this turn", "has received no damage since the end of its controller's previous turn"],
		["не получает урона до конца хода", "не получал урона с конца предыдущего хода своего владельца"]],
	"BGVLTt": [["receives no damage before the end of it's controller's turn", "has received no damage since the end of its controller's previous turn"],
		["receives no damage before the end of its controller's turn", "has received no damage since the end of its controller's previous turn"],
		["не получил урона до конца хода", "не получал урона с конца предыдущего хода своего владельца"]],
	# Wall and spirit boosts last until the end of the opponent's turn.
	"WLLVTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"WLIFTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"WLWDTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"PHWLTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	"WZSPTt": _OPPONENT_TURN_EN + _OPPONENT_TURN_RU,
	# The burn lasts until the end of the elemental's controller's turn.
	"FRELTt": [["until the next turn", "until the end of the Fire Elemental controller's turn"], ["до начала следующего хода", "до конца хода владельца элементаля огня"]],
	# The frenzy reaches only the Mother Bee's own bees.
	"MOBETt": [["All Bees gain Berserk until", "All friendly Bees gain Berserk until"], ["все пчелы становятся агрессивными", "все дружественные пчелы становятся агрессивными"]],
	# Hoppers rise only at the end of their owner's turn.
	"HOPRTt": [["At the end of turn if", "At the end of its owner's turn if"], ["если в конце хода в могильнике", "если в конце хода владельца в могильнике"]],
	"MXHPTt": [["At the end of turn if", "At the end of its owner's turn if"], ["если в конце хода в могильнике", "если в конце хода владельца в могильнике"]],
	"MNHPTt": [["At the end of turn if", "At the end of its owner's turn if"], ["если в конце хода в могильнике", "если в конце хода владельца в могильнике"]],
	"KBELTt": [["get up all kobolds", "get up all friendly Kobolds"], ["поднимает всех кобольдов", "поднимает всех дружественных кобольдов"]],
	# Only untapped targets are counted.
	"MTSCTt": [["number of enemy Walls", "number of untapped enemy Walls"], ["количество телохранителей противника", "количество не отдыхающих телохранителей противника"]],
	"MTPTTt": [["number of enemy creatures", "number of untapped enemy creatures"], ["количество созданий противника", "количество не отдыхающих созданий противника"]],
	# The Russian Steel and Iron Mechos texts name the Bronze one.
	"STMCTt": [["урон от бронзового мехоса", "урон от стального мехоса"]],
	"IRMCTt": [["урон от бронзового мехоса", "урон от железного мехоса"]],
	"LMWKTt": [["Rest: owner draws", "Rest: controller draws"]],
	# Halos take what the opponent has, up to their number.
	"RVHLTt": [["отбирает у противника 2 ед.", "отбирает у противника до 2 ед."]],
	"SEHLTt": [["отбирает у противника 4 ед.", "отбирает у противника до 4 ед."]],
	"SWHLTt": [["отбирает у противника 6 ед.", "отбирает у противника до 6 ед."]],
}

## Second game: these keep working in the Colourless Plane, where other
## enchantments lie dormant (#498).
const _PALE_EN := ". Works even while the enchanted creature is in pale aspect"
const _PALE_RU := ". Заклинание работает, даже если зачарованное создание находится в Бесцветном Плане"
const _WATER_LINK := [["toughness when it goes to the graveyard", "toughness when it goes to the graveyard" + _PALE_EN],
	["toughness when it goes to graveyard", "toughness when it goes to graveyard" + _PALE_EN],
	["на момент попадания его в могильник", "на момент попадания его в могильник" + _PALE_RU]]
const _BARRIER := [["hero is reduced by 3", "hero is reduced by 3" + _PALE_EN], ["от любой магической атаки", "от любой магической атаки" + _PALE_RU]]
const _LIFEGUARD := [["This spell can be cast in block phase", "This spell can be cast in block phase" + _PALE_EN], ["this enchantment aftewards", "this enchantment afterwards" + _PALE_EN],
	["может колдоваться в фазе защиты", "может колдоваться в фазе защиты" + _PALE_RU]]
const _GIFT := [["2 turns earlier for owner of enchanted creature", "2 turns earlier for owner of enchanted creature" + _PALE_EN],
	["начнется на 2 хода раньше", "начнется на 2 хода раньше" + _PALE_RU]]
const _ETHER_SPRING := [["1 эфирный канала", "1 эфирный канал"], ["at the beginning of turn", "at the beginning of his or her turn" + _PALE_EN],
	["в начале хода", "в начале своего хода" + _PALE_RU]]
const _DISEASE := [["at the end of turn", "at the end of turn. This includes creatures in pale aspect"],
	["не восстанавливают здоровье в конце хода", "не восстанавливают здоровье в конце хода. Существа в Бесцветном Плане тоже не могут избежать этого"]]
## Only a creature left with no health at all dies outright.
const _DWINDLE := [["is reduced by 4", "is reduced by 4. If it falls to 0, the creature dies: it can neither regenerate nor dissipate"],
	["Уменьшает на 4 здоровье зачарованного создания", "Уменьшает на 4 здоровье зачарованного создания. Если оно станет равным 0, создание погибает: его не спасут ни регенерация, ни переход в Бесцветный План"],
	["Здоровье зачарованного создания уменьшается на 4", "Здоровье зачарованного создания уменьшается на 4. Если оно станет равным 0, создание погибает: его не спасут ни регенерация, ни переход в Бесцветный План"]]
const _PALE_WARP := [["At the begin of each turn if", "At the beginning of each of the enchanted hero's turns, if"], ["В начале хода уничтожается", "В начале хода зачарованного героя уничтожается"]]
const _CRIPPLE := [["При каждом ходе противник", "В начале каждого своего хода противник"]]

const EDITIONS := {
	"el1": {
		"PLMRTt": [["equal to destroyed creature's toughness", "equal to destroyed creature's toughness. Regeneration cannot save the creature"],
			["может использоваться в фазу защиты", "может использоваться в фазу защиты. Регенерация не спасает создание"],
			["pendant la phase de blocage", "pendant la phase de blocage. La Régénération ne sauve pas la créature"]],
		# Every creature it strikes counts, including those that survive.
		"FRNTTt": [["where X - number of destroyed creatures", "where X is the number of creatures it strikes, including those that survive"],
			["где X – число уничтоженных созданий", "где X – число созданий, которые оно поразило, включая выживших"]],
		# The first French edition was printed before the later rule changes the
		# other editions describe; the battle follows the later rules.
		"CHNLTt": [["gagnez X éther", "gagnez 4+X éther, le héros ennemi gagne X points de Vie"]],
		"COPLTt": [["gagne 3 points de Vie", "gagne 5 points de Vie"]],
		"Ab52": [["gagne 3 points de Vie", "gagne 5 points de Vie"]],
		"DSIGTt": [["inflige X points de dommages à la créature ciblée, cette créature ne peut pas utiliser Régénération ce tour-ci", "enlève du jeu la créature ciblée dont le coût est inférieur ou égal à X, la Régénération ne peut pas contrer cet effet"]],
		"FRGSTt": [["de toutes les créatures ennemies", "de toutes les créatures"]],
		"Ab92": [["de toutes les créatures ennemies", "de toutes les créatures"]],
		"BRMZTt": [["reçoit 1 point de dommages", "reçoit 2 points de dommages"]],
		"IRMZTt": [["reçoit 2 points de dommages", "reçoit 4 points de dommages"]],
		"STMZTt": [["reçoit 3 points de dommages", "reçoit 5 points de dommages"]],
		"MDBLTt": [["Inflige 3 points", "Inflige 2 points"]],
		"MNTSTt": [["Repos : force la créature ciblée à se reposer", "Repos, 1 éther : force la créature ciblée à se reposer, sauf pendant la phase de blocage"]],
		"Ab165": [["Repos : force la créature ciblée à se reposer", "Repos, 1 éther : force la créature ciblée à se reposer, sauf pendant la phase de blocage"]],
		"MTPTTt": [["Repos : force toutes les créatures ennemies de la race ciblée à se reposer", "Repos, X éther : force les X créatures ennemies de la race ciblée à se reposer, sauf pendant la phase de blocage"]],
		"Ab170": [["Repos : force toutes les créatures ennemies de la race ciblée à se reposer", "Repos, X éther : force les X créatures ennemies de la race ciblée à se reposer, sauf pendant la phase de blocage"]],
		"MTSCTt": [["Repos : force tous les murs ennemis à se reposer", "Repos, X éther : force les X murs ennemis à se reposer, sauf pendant la phase de blocage"]],
		"Ab171": [["Repos : force tous les murs ennemis à se reposer", "Repos, X éther : force les X murs ennemis à se reposer, sauf pendant la phase de blocage"]],
		"GRFGTt": [["augmentent de 1 point", "augmentent de 1 point. Repos : inflige 2 points de dommages à la créature ou au héros ciblé"]],
		"BLDGTt": [["Vol. Repos", "Vol. Au début du tour, s'il est dans le cimetière, il revient dans la main de son contrôleur. Repos"]],
		"BUDGTt": [["Vol. Repos", "Vol. Au début du tour, s'il est dans le cimetière, il revient dans la main de son contrôleur. Repos"]],
		"GRDGTt": [["Vol. Repos", "Vol. Au début du tour, s'il est dans le cimetière, il revient dans la main de son contrôleur. Repos"]],
		"RDDGTt": [["Vol. Repos", "Vol. Au début du tour, s'il est dans le cimetière, il revient dans la main de son contrôleur. Repos"]],
		"SPLKTt": [["Sacrifier une créature : gagnez", "Recyclage. 1 éther, sacrifier une créature : gagnez"]],
		"SPWBTt": [["gagne 2 points de Vie par créature dans le cimetière", "gagne 1 point de Vie à chaque fois qu'une créature en jeu va dans le cimetière"]],
		"Ab230": [["gagne 2 points de Vie par créature dans le cimetière", "gagne 1 point de Vie à chaque fois qu'une créature en jeu va dans le cimetière"]],
		"TRLBTt": [["tire 1 sort supplémentaire pour chaque enchantement ou rituel lancé", "tire 1 sort supplémentaire et reçoit 3 points de dommages pour chaque enchantement ou rituel lancé"]],
		"Ab255": [["tire 1 sort supplémentaire pour chaque enchantement ou rituel lancé", "tire 1 sort supplémentaire et reçoit 3 points de dommages pour chaque enchantement ou rituel lancé"]],
		"WKHRTt": [["inflige 6 points", "inflige 3 points"]],
		"WNPZTt": [["payer 2 points de Vie et 2 éther", "payer 4 points de Vie et 4 éther"]],
		"Ab301": [["payer 2 points de Vie et 2 éther", "payer 4 points de Vie et 4 éther"]],
	},
	"el2": {
		EL2_ALPHA_TITLE_KEY: [[EL2_ALPHA_TITLE_TYPO, 'Альфа-100Ф "Сталь"']],
		"WTLKTt": _WATER_LINK, "Ab283": _WATER_LINK, "ENBRTt": _BARRIER, "Ab322": _BARRIER, "LFGRTt": _LIFEGUARD, "Ab328": _LIFEGUARD,
		"GIFTTt": _GIFT, "Ab363": _GIFT, "MNBRTt": _ETHER_SPRING, "Ab365": _ETHER_SPRING, "MNSTTt": _ETHER_SPRING, "Ab366": _ETHER_SPRING,
		"FTDSTt": _DISEASE, "Ab97": _DISEASE, "DWNDTt": _DWINDLE, "Ab70": _DWINDLE,
		"PLWPTt": _PALE_WARP, "Ab343": _PALE_WARP, "OCRPTt": _CRIPPLE, "Ab360": _CRIPPLE,
		# A Pale creature cannot escape these into the Colourless Plane (#498).
		"EXILTt": [["can not be used to counter this effect", "can not be used to counter this effect, nor can a Pale creature dissipate"],
			["чтобы воспротивиться этому", "чтобы воспротивиться этому. Бесцветное создание не спасет и переход в Бесцветный План"]],
		"DSIGTt": [["to prevent this", "to prevent this, nor can a Pale creature dissipate"],
			["для предотвращения данного эффекта", "для предотвращения данного эффекта; бесцветное создание не спасет и переход в Бесцветный План"]],
		"PLMRTt": [["Regeneration ability to prevent this", "Regeneration ability to prevent this, nor can a Pale creature dissipate"],
			["может использоваться в фазу защиты", "может использоваться в фазу защиты. Создание не спасут ни регенерация, ни переход в Бесцветный План"]],
		# Unsummoned creatures return to their original owner; Lock Aspect hurts the owner.
		"PRBNTt": [["enchanted creature's controller loses life", "enchanted creature's owner loses life"]],
		# Counts the caster's creatures that are not Pale, in either aspect.
		"OFLXTt": [["number of bright aspect creatures under control", "number of non-Pale creatures under the caster's control"],
			["сколько эфирных созданий находится под контролем героя", "сколько не бесцветных созданий находится под контролем героя"]],
		# Pale Devourers: the life is the prey's remaining toughness, and every
		# reward needs the prey to die. (Since 1.03 the Pale Scourge spares walls,
		# as its 1.03 text says.)
		"OUD1Tt": [["equal to destroyed creature's toughness", "equal to destroyed creature's remaining toughness"],
			["Владелец получает столько здоровья, сколько здоровья было у уничтоженного создания", "Если создание погибло, владелец получает столько здоровья, сколько здоровья у него оставалось"]],
		"OUD2Tt": [["Владелец получает столько здоровья", "Если создание погибло, владелец получает столько здоровья"]],
		"OUD3Tt": [["Владелец получает 1 эфирный канал", "Если создание погибло, владелец получает 1 эфирный канал"]],
		# The spell given up to manifest is a random one.
		"OSJ1Tt": [["Sacrifice spell from hand", "Discard a random spell from hand"], ["жертвой заклинания с руки", "жертвой случайного заклинания с руки"]],
		"OSJ2Tt": [["Sacrifice spell from hand", "Discard a random spell from hand"], ["жертвой заклинания с руки", "жертвой случайного заклинания с руки"]],
		"OSJ3Tt": [["Sacrifice spell from hand", "Discard a random spell from hand"], ["жертвой заклинания с руки", "жертвой случайного заклинания с руки"]],
		# Only creatures that really die are counted, and nobody takes damage
		# (the first game hurt the attacking hero instead).
		"FRNTTt": [["where X is the number of destroyed creatures", "where X is the number of creatures that actually die (those that survive, for example by regenerating, are not counted). The caster takes no damage"],
			["за каждое уничтоженное создание", "за каждое погибшее создание (выжившие, например благодаря регенерации, не в счёт). Сотворивший заклинание урона не получает"]],
		# Update 1.03 swapped the copy prices (its English creature texts say so):
		# the Spellweaver pays 1+X, the Spellshifter 2+X.
		"OUE2Tt": [["Rest, pay 2+X ether: gain copy", "Rest, pay 1+X ether: gain copy"], ["Отдых, 2 + X квантов эфира: герой получает копию", "Отдых, 1 + X квантов эфира: герой получает копию"]],
		"Ab337": [["Rest, pay 2+X ether: gain copy", "Rest, pay 1+X ether: gain copy"], ["Отдых, 2 + X квантов эфира: герой получает копию", "Отдых, 1 + X квантов эфира: герой получает копию"]],
		"OUE3Tt": [["Rest, pay 1+X ether: destroy target", "Rest, pay 2+X ether: destroy target"], ["Отдых, 1+X квантов эфира: уничтожает", "Отдых, 2+X квантов эфира: уничтожает"]],
		"Ab338": [["Rest, pay 1+X ether: destroy target", "Rest, pay 2+X ether: destroy target"], ["Отдых, 1+X квантов эфира: уничтожает", "Отдых, 2+X квантов эфира: уничтожает"]],
	},
}

## The second game's artifact recipe texts, replaced whole: they now say
## what the battle tracker really checks, name the artifacts it creates
## (T_CUSTOM_ARTEFACT_* names) and the spells by their card names, and add
## the blank and the winning kill it needs. The English Wand of Hunger text
## shipped as a copy of the Wand of Curses one.
const EN_RECIPE := "During a combat"
const RU_RECIPE := "В течение боя"

## Texts replaced whole when they contain the first string.
const WHOLE := {
	"el2": {
		"MT_E2_ARTEFACT_RECIPE_1": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Summon one Pteros or Reinforced Pteros, and no second one of either kind.\n" +
				"2. Remove at least one enchantment from it with the Purify spell (whoever cast the enchantments or the Purify).\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. If the Pteros is alive at the end of the combat, the Rod of Pteroses is created; if it died, the Wand of Purify is created.\n" +
				"2. The more enchantments removed from the Pteros, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Вызвать одного птероса или Армированного птероса, и ни одного второго.\n" +
				"2. Снять с него хотя бы одну чару заклинанием «Очистка» (неважно, кто наколдовал чары или «Очистку»).\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Если птерос жив к концу боя, создается Жезл Птеросов; если он погиб, создается Кольцо Очищения.\n" +
				"2. Чем больше чар снято с птероса, тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_2": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Cast all four gas spells: Drowsy Gas, Depressing Gas, Frenzy Gas and Suffocating Gas.\n" +
				"2. Cast Pain Link on at least two creatures the hero summoned; both links must still be active when the enemy hero dies.\n" +
				"3. The enemy hero must die from Suffocating Gas damage at the end of a turn.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Ring of Gases is created, charged with the gas spell cast most often (the Ring of Suffocation if that is Suffocating Gas).\n" +
				"2. The more gas spells cast and active Pain Links, the more powerful the artifact; the Ring of Suffocation also grows with the hero's remaining health.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Сколдовать все 4 газа: «Ослабляющий Газ», «Подавляющий Газ», «Веселящий Газ» и «Удушающий Газ».\n" +
				"2. Наложить «Болевую Связь» как минимум на 2 вызванных героем создания; обе чары должны быть активны в момент смерти героя противника.\n" +
				"3. Герой противника должен умереть от урона «Удушающего Газа» в конце хода.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Скипетр Газов с зарядами газа, сколдованного чаще всего (Скипетр Удушения, если это «Удушающий Газ»).\n" +
				"2. Чем больше сколдовано газов и активно «Болевых Связей», тем мощнее артефакт; Скипетр Удушения тем мощнее, чем больше здоровья осталось у героя.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_3": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Destroy at least one enemy creature with a Mechos' Destroy ability (a creature damaged by a Mechos dies at the end of the combat phase).\n" +
				"2. At the end of the combat, control at least one of each Mechos: Bronze Mechos, Iron Mechos and Steel Mechos.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Rod of Mechoses is created, charged with the Mechos type the hero controls the most at the end of the combat.\n" +
				"2. The more enemy creatures destroyed this way, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Уничтожить хотя бы одно создание противника способностью мехоса «Токсичный» (создание, раненное мехосом, погибает в конце фазы боя).\n" +
				"2. К концу боя иметь под контролем хотя бы по одному мехосу каждого типа: Бронзовый, Железный и Стальной мехос.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Жезл Мехосов с зарядами мехосов того типа, которых под контролем героя больше всего к концу боя.\n" +
				"2. Чем больше созданий противника уничтожено «Токсичным», тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_4": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Cast either only creature summoning spells, or no summoning spells at all.\n" +
				"2. Without summons, cast no spell that adds or removes spells from a hand: Amnesia, Fresh Wind, Sclerosis, Enforcements or Renewal (Curse and Malison are allowed).\n" +
				"3. End at least three turns with no spells left in the hero's hand.\n" +
				"4. When the enemy hero dies, neither hero may have any spells in hand.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. With summons only, the Wand of Curses is created (Curse charges); without summons, the Wand of Malisons (Malison charges).\n" +
				"2. The more turns the hero ended with an empty hand, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Колдовать либо только заклинания вызова созданий, либо ни одного такого заклинания.\n" +
				"2. Без вызовов нельзя колдовать заклинания, дающие или сбрасывающие заклинания с руки: «Амнезия», «Свежий Ветер», «Склероз», «Форсирование», «Обновление» («Напасть» и «Проклятие» можно).\n" +
				"3. Как минимум 3 хода закончить без единого заклинания в руке.\n" +
				"4. В момент смерти героя противника ни у одного героя не должно быть заклинаний в руке.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Если колдовались только вызовы, создается Кольцо Напасти (заряды «Напасти»), иначе - Кольцо Проклятья (заряды «Проклятия»).\n" +
				"2. Чем больше ходов герой закончил с пустой рукой, тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_5": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Summon no more than one creature. A creature that was summoned must survive until the end of the combat.\n" +
				"2. Cast one (and only one) of the spells Hunger, Ravaging Hunger or Curse of Hunger.\n" +
				"3. When the enemy hero dies, the enemy's graveyard must hold at least 5 creatures.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Wand of Hunger is created, charged with the Hunger spell that was cast.\n" +
				"2. The more creatures in the enemy's graveyard, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Вызвать не более одного создания. Если создание было вызвано, к концу боя оно должно уцелеть.\n" +
				"2. Сколдовать одно и только одно из заклинаний «Голод», «Опустошающий Голод» или «Проклятие Голода».\n" +
				"3. В момент смерти героя противника в его могильнике должно быть не менее 5 созданий.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Кольцо Голода с зарядами сколдованного заклинания Голода.\n" +
				"2. Чем больше созданий в могильнике противника, тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_6": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Have Ether Thorns active from the start of one of the hero's turns.\n" +
				"2. During that turn, cast Ether Drop, Ether Tap or Ether Draw (any number).\n" +
				"3. End that turn with no ether left.\n" +
				"4. Cast no healing spell that turn (Cannibalism, Tap Life, Healing, Greater Healing, Symbiosis), and no Lesser Healing at all in the combat.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Wand of Ether Harvest is created, charged with the ether spell cast most often that turn.\n" +
				"2. The more such spells cast and Ether Thorns active (the enemy's count too), the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. С начала одного из ходов героя иметь активную чару «Колючий Эфир».\n" +
				"2. В течение этого хода сколдовать «Каплю Эфира», «Эфирный Родник» или «Эфирный Фонтан» (сколько угодно).\n" +
				"3. Закончить этот ход, израсходовав весь эфир.\n" +
				"4. Не колдовать в этот ход лечащих заклинаний («Каннибализм», «Откачка Жизни», «Лечение», «Исцеление», «Симбиоз»), а «Оздоровление» - за весь бой.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Кольцо Эфира с зарядами эфирного заклинания, сколдованного в тот ход чаще всего.\n" +
				"2. Чем больше таких заклинаний и активных чар «Колючий Эфир» (в том числе у противника), тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_7": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Steal ether from the enemy hero with the Halos' Ethereal Thief ability.\n" +
				"2. At the end of the combat, have at least one River Halo, Sea Halo and Swamp Halo, and no other creatures the hero summoned.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Rod of Halos is created, charged with the Halo type the hero has the most at the end of the combat.\n" +
				"2. The more ether stolen and Halos of that type remaining, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Украсть эфир у героя противника способностью нимбов «Эфирный вор».\n" +
				"2. К концу боя иметь хотя бы по одному Речному, Морскому и Болотному нимбу и ни одного другого вызванного героем создания.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Жезл Нимбов с зарядами нимбов того типа, которых больше всего к концу боя.\n" +
				"2. Чем больше украдено эфира и чем больше нимбов этого типа осталось, тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_8": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Poison the enemy hero with Weak Toxin, Strong Toxin, Envenoming or Snake's Venom.\n" +
				"2. Poisons must take more than half of the health the enemy hero had at the start of the combat.\n" +
				"3. The enemy hero must die from poison damage.\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Rod of Venom is created, charged with the poison spell that did the most damage.\n" +
				"2. The fewer turns it took to kill the enemy, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Травить героя противника чарами «Слабый Токсин», «Сильный Токсин», «Отравление» или «Змеиный Яд».\n" +
				"2. Яды должны отнять больше половины здоровья, которое было у героя противника в начале боя.\n" +
				"3. Герой противника должен умереть от урона яда.\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Скипетр Отравления с зарядами яда, нанесшего больше всего урона.\n" +
				"2. Чем меньше ходов понадобилось, чтобы убить противника, тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
		"MT_E2_ARTEFACT_RECIPE_9": [[EN_RECIPE, "During a combat the hero must do the following:\n" +
				"\n" +
				"1. Cast no spells other than cantrips: Aviak Scout, Timidity, Twisted Enhancement, Enfeeblement and Lesser Unsummoning.\n" +
				"2. Remove at least 4 enchantments in total with Lesser Unsummoning (a creature returned to the hand loses its enchantments).\n" +
				"\n" +
				"Result:\n" +
				"\n" +
				"1. The Rod of Cantrips is created, charged with the cantrip cast most often.\n" +
				"2. The more enchantments removed with Lesser Unsummoning, and the more with a single spell, the more powerful the artifact.\n" +
				"\n" +
				"The artifact is made only if the hero carries an Artefact Blank and wins the combat by killing the enemy hero; the blank is used up. Only one recipe can be completed in a combat."],
			[RU_RECIPE, "В течение боя герой должен:\n" +
				"\n" +
				"1. Не колдовать ничего, кроме примитивов: «Авиак-разведчик», «Нерешительность», «Искаженное Улучшение», «Бессилие» и «Малое Развоплощение».\n" +
				"2. Снять «Малым Развоплощением» в сумме не менее 4 чар (с возвращенного в руку создания снимаются все его чары).\n" +
				"\n" +
				"Результат:\n" +
				"\n" +
				"1. Создается Жезл Примитивов с зарядами примитива, сколдованного чаще всего.\n" +
				"2. Чем больше чар снято «Малым Развоплощением» и чем больше одним заклинанием, тем мощнее артефакт.\n" +
				"\n" +
				"Артефакт создается, только если у героя есть Заготовка артефакта и бой выигран убийством героя противника; заготовка расходуется. За один бой можно выполнить только один рецепт."]],
	},
}

## `value`, the text `key` of `edition`, with its corrections applied.
static func apply(edition: String, key: String, value: String) -> String:
	var fixes: Array = SHARED.get(key, []) + Dictionary(EDITIONS.get(edition, {})).get(key, [])
	for whole: Array in Dictionary(WHOLE.get(edition, {})).get(key, []):
		if value.contains(whole[0]): value = whole[1]
	for fix: Array in fixes:
		var old: String = fix[0]
		var new: String = fix[1]
		if old.is_empty():
			if not value.strip_edges().ends_with(new.strip_edges()): value = value.strip_edges() + new
		else:
			value = value.replace(old, new)
	return value
