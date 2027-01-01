class_name ELExpeditionEncounters
extends RefCounted
## Opponents reuse the mounted Etherlords II campaign's mob definitions.

const BOSSES := [
	["e2mission31_41_51", "m41 - Worm Queen"],
	["e2mission23", "m23 - Mother Tick"],
	["e2mission34_44_54", "m54 - White Lord"],
]
const ALTERNATE_BOSSES := [
	[["e2mission13", "m13 - Bee Hive Boss"], 4, 21],
	[["e2mission24_32", "m24 - Red Dragon"], 5, 32],
]
const FIGHTS := [
	[
		["e2mission11", "m11 - Fingus Spitting"],
		["e2mission11", "m11 - Bee Warrior"],
		["e2mission21", "m21 - Stink Rat"],
		["e2mission21", "m21 - River Halo"],
		["e2mission31_41_51", "m41 - Bronze Abomination"],
	],
	[
		["e2mission22_53", "m22 - Disease Rat"],
		["e2mission22_53", "m22 - Magic Hornet"],
		["e2mission22_53", "m22 - Orc Guard"],
		["e2mission21", "m21 - Aviak Assassin"],
	],
	[
		["e2mission33", "m33 - Sorcerer2"],
		["e2mission33", "m33 - Shaman Spirit"],
		["e2mission33", "m33 - Bee Queen"],
		["e2mission43", "m43 - Wyrm"],
	],
]
const ELITES := [
	[
		["e2mission11", "m11 - Synth Boss"],
		["e2mission21", "m21 - KHero03"],
	],
	[
		["e2mission22_53", "m22 - SHero1"],
		["e2mission22_53", "m22 - KHero2"],
		["e2mission23", "m23 - Pale Reaper"],
	],
	[
		["e2mission33", "m33 - Lamia Warlord"],
		["e2mission43", "m43 - Fighter3"],
		["e2mission43", "m43 - Devourer3 (Boss)"],
	],
]
const BOSS_LEVELS := [3, 7, 7]
const BOSS_HEALTH := [19, 30, 45]
const BOSS_VARIABLES := [{"Adv_WormsCount": 2.0}, {"Adv_TickCount": 2.0}, {}]

## Rules 16. Each entry names a campaign opponent, its faction, its creature line
## and its figure. A newcomer had to be as hard as somebody already in that act:
## in tools/expedition_opponent_survey.gd (elites with --tactics) its margin fell
## within the range of the pools above, its wins within one duel of theirs.
const ROSTER_FIGHTS := [
	[
		[["e2mission21", "m21 - Bat"], "Red", "Bat", "Bat"],
		[["e2mission13", "m13 - Vampire Bat"], "Red", "Bat", "BatVampire"],
		[["e2mission13", "m13 - Orc Guard"], "Red", "Orc", "OrcGuard"],
		[["e2mission21", "m21 - Orc Shaman"], "Red", "Orc", "OrcShaman"],
		[["e2mission42", "m42 - Disease Rat"], "Red", "Rat", "RatDisease"],
		[["e2mission23", "m23 - Plague Rat"], "Red", "Rat", "RatPlague"],
		[["e2mission21", "m21 - Stink Rat"], "Red", "Rat", "RatStink"],
		[["e2mission31_41_51", "m51 - Wall of Magma"], "Red", "Wall", "WallOfMagma"],
		[["e2mission31_41_51", "m31 - Aviak Scout"], "Blue", "Aviak", "AviakScout"],
		[["e2mission23", "m23 - Fire Elemental"], "Blue", "Elemental", "ElementalFire"],
		[["e2mission21", "m21 - Gibberling"], "Blue", "Gibberling", "Gibberling"],
		[["e2mission21", "m21 - River Halo"], "Blue", "Halo", "HaloRiver"],
		[["e2mission13", "m13 - Spirit Wizard"], "Blue", "Spirit", "SpiritWizard"],
		[["e2mission11", "m11 - Bee Warrior"], "Green", "Bee", "BeeWarrior"],
		[["e2mission12_52", "m12 - Fingus Carnivorous"], "Green", "Fingus", "FingusCarnivorous"],
		[["e2mission11", "m11 - Fingus Spitting"], "Green", "Fingus", "FingusSpitting"],
		[["e2mission12_52", "m52 - Mantis Scribe 2"], "Green", "Mantis", "MantisScribe"],
		[["e2mission11", "m11 - Treant Sapling"], "Green", "Treant", "TreantSapling"],
		[["e2mission31_41_51", "m41 - Bronze Abomination"], "Black", "Abomination", "AbominationBronze"],
		[["e2mission43", "m43 - Male Fighter"], "Black", "Fighter", "FighterMale"],
		[["e2mission13", "m13 - Mechos Bronze"], "Black", "Mechos", "MechosBronze"],
		[["e2mission43", "m43 - Bronze Mechozaurus"], "Black", "Mechozaurus", "MechozaurusBronze"],
		[["e2mission31_41_51", "m41 - Pteros"], "Black", "Pteros", "Pteros"],
		[["e2mission43", "m43 - Enchanter1"], "White", "Enchanter", "Enchanter1"],
		[["e2mission34_44_54", "m34 - Enchanter3"], "White", "Enchanter", "Enchanter3"],
		[["e2mission31_41_51", "m51 - Fighter1"], "White", "Fighter", "Fighter1"],
		[["e2mission31_41_51", "m31 - Warlock1"], "White", "Warlock", "Warlock1"],
	],
	[
		[["e2mission13", "m13 - Ogre Gray"], "Red", "Ogre", "OgreGray"],
		[["e2mission22_53", "m22 - Orc Guard"], "Red", "Orc", "OrcGuard"],
		[["e2mission22_53", "m22 - Disease Rat"], "Red", "Rat", "RatDisease"],
		[["e2mission34_44_54", "m44 - Wall of Inferno Flames"], "Red", "Wall", "WallOfInfernoFlames"],
		[["e2mission22_53", "m53 - Wall of Lava"], "Red", "Wall", "WallOfLava"],
		[["e2mission21", "m21 - Aviak Assassin"], "Blue", "Aviak", "AviakAssassin"],
		[["e2mission33", "m33 - Air Elemental"], "Blue", "Elemental", "ElemetalAir"],
		[["e2mission22_53", "m53 - Gibberling Gang"], "Blue", "Gibberling", "GibberlingGang"],
		[["e2mission34_44_54", "m44 - Lamia Monk"], "Blue", "Lamia", "LamiaMonk"],
		[["e2mission33", "m33 - Cleric Spirit"], "Blue", "Spirit", "SpiritCleric"],
		[["e2mission22_53", "m22 - Magic Hornet"], "Green", "Hornet", "HornetMagic"],
		[["e2mission43", "m43 - Mystic Hornet"], "Green", "Hornet", "HornetMystic"],
		[["e2mission12_52", "m52 - Mantis Patriarch"], "Green", "Mantis", "MantisPatriarch"],
		[["e2mission42", "m42 - Tick Warrior"], "Green", "Tick", "TickWarrior"],
		[["e2mission31_41_51", "m51 - Treant"], "Green", "Treant", "Treant"],
		[["e2mission23", "m23 - Iron Abomination"], "Black", "Abomination", "AbominationIron"],
		[["e2mission24_32", "m24 - Sawer Man"], "Black", "Cutter", "CutterSawerMan"],
		[["e2mission34_44_54", "m44 - Female Fighter"], "Black", "Fighter", "FighterFemale"],
		[["e2mission31_41_51", "m51 - Hopper"], "Black", "Hopper", "Hopper"],
		[["e2mission11", "m11 - Mech Worm"], "Black", "Worm", "MechWorm"],
		[["e2mission43", "m43 - Enchanter2"], "White", "Enchanter", "Enchanter2"],
		[["e2mission33", "m33 - Enchanter3"], "White", "Enchanter", "Enchanter3"],
		[["e2mission31_41_51", "m31 - Sorcerer1"], "White", "Sorcerer", "Sorcerer1"],
		[["e2mission43", "m43 - Warlock2"], "White", "Warlock", "Warlock2"],
		[["e2mission33", "m33 - Warlock3"], "White", "Warlock", "Warlock3"],
	],
	[
		[["e2mission13", "m13 - Vampire Bat"], "Red", "Bat", "BatVampire"],
		[["e2mission23", "m23 - Orc Elder"], "Red", "Orc", "OrcElder"],
		[["e2mission22_53", "m53 - Orc Warrior"], "Red", "Orc", "OrcWarrior"],
		[["e2mission34_44_54", "m34 - Rock Wall"], "Red", "Wall", "WallRock"],
		[["e2mission23", "m23 - Shadow Wolf"], "Red", "Wolf", "WolfShadow"],
		[["e2mission33", "m33 - Aviak Elder"], "Blue", "Aviak", "AviakElder"],
		[["e2mission33", "m33 - Water Elemental"], "Blue", "Elemental", "ElementalWater"],
		[["e2mission13", "m13 - Gibberling Instigator"], "Blue", "Gibberling", "GibberlingInstigator"],
		[["e2mission24_32", "m32 - Sea Halo"], "Blue", "Halo", "HaloSea"],
		[["e2mission33", "m33 - Shaman Spirit"], "Blue", "Spirit", "SpiritShaman"],
		[["e2mission33", "m33 - Bee Queen"], "Green", "Bee", "BeeQueen"],
		[["e2mission14", "m14 - Evil Eye Warrior"], "Green", "EvilEye", "EvilEyeWarrior"],
		[["e2mission42", "m42 - Mantis"], "Green", "Mantis", "Mantis"],
		[["e2mission24_32", "m32 - Swamp Snake"], "Green", "Snake", "SnakeSwamp"],
		[["e2mission22_53", "m22 - Tick Queen"], "Green", "Tick", "TickQueen"],
		[["e2mission12_52", "m52 - Steel Abomination"], "Black", "Abomination", "AbominationSteel"],
		[["e2mission34_44_54", "m34 - Razor Man"], "Black", "Cutter", "CutterRazorMan"],
		[["e2mission43", "m43 - Wyrm"], "Black", "Worm", "MechWyrm"],
		[["e2mission13", "m13 - Mechos Steel"], "Black", "Mechos", "MechosSteel"],
		[["e2mission43", "m43 - Wall of Distortion"], "Black", "Wall", "WallOfDistortion"],
		[["e2mission34_44_54", "m34 - Devourer3"], "White", "Devourer", "Devourer3"],
		[["e2mission31_41_51", "m41 - Fighter1"], "White", "Fighter", "Fighter1"],
		[["e2mission13", "m13 - Outer Fighter 2"], "White", "Fighter", "Fighter2"],
		[["e2mission33", "m33 - Sorcerer2"], "White", "Sorcerer", "Sorcerer2"],
		[["e2mission31_41_51", "m51 - Warlock1_2"], "White", "Warlock", "Warlock1"],
	],
]
const ROSTER_ELITES := [
	[
		[["e2mission24_32", "m32 - CHero3"], "Red", "RedFemale-2", "RedFemale-2"],
		[["e2mission21", "m21 - Avatar"], "Red", "RedMainHero-1", "RedMainHero-1"],
		[["e2mission24_32", "m32 - CHero1"], "Red", "RedMale-1", "RedMale-1"],
		[["e2mission21", "m21 - KHero03"], "Blue", "BlueFishFemale-2", "BlueFishFemale-2"],
		[["e2mission33", "m33 - KHero1"], "Blue", "BlueFishFemale-3", "BlueFishFemale-3"],
		[["e2mission43", "m43 - KHero1"], "Blue", "BlueWingMale-4", "BlueWingMale-4"],
		[["e2mission22_53", "m22 - VHero1"], "Green", "GreenEggFemale-1", "GreenEggFemale-1"],
		[["e2mission33", "m33 - VHero1"], "Green", "GreenEggMale-2", "GreenEggMale-2"],
		[["e2mission12_52", "m52 - Keeper 2"], "Green", "GreenMale-4", "GreenMale-4"],
		[["e2mission14", "m14 - SHero2"], "Black", "BlackMale-3", "BlackMale-3"],
		[["e2mission31_41_51", "m31 - S_Pirat"], "Black", "BlackMale-4", "BlackMale-4"],
		[["e2mission11", "m11 - Synth Boss"], "Black", "BlackMaleWarrior-1", "BlackMaleWarrior-1"],
		[["e2mission43", "m43 - Fighter2_2"], "White", "Fighter", "Fighter2"],
		[["e2mission43", "m43 - Warlock3"], "White", "Warlock", "Warlock3"],
	],
	[
		[["e2mission22_53", "m53 - Orc Elder 2"], "Red", "Orc", "OrcElder"],
		[["e2mission43", "m43 - CHero2"], "Red", "RedMale-4", "RedMale-4"],
		[["e2mission13", "m13 - Hero Red 2"], "Red", "RedMaleWarrior-1", "RedMaleWarrior-1"],
		[["e2mission22_53", "m22 - KHero2"], "Blue", "BlueFishFemale-2", "BlueFishFemale-2"],
		[["e2mission21", "m21 - KHero04_Defender"], "Blue", "BlueWingFemale-3", "BlueWingFemale-3"],
		[["e2mission34_44_54", "m34 - KHero3"], "Blue", "BlueWingFemale-4", "BlueWingFemale-4"],
		[["e2mission12_52", "m52 - Bee Queen"], "Green", "Bee", "BeeQueen"],
		[["e2mission42", "m42 - VHero2"], "Green", "GreenEggFemale-3", "GreenEggFemale-3"],
		[["e2mission12_52", "m52 - Tick Queen"], "Green", "Tick", "TickQueen"],
		[["e2mission23", "m23 - SHero1"], "Black", "BlackFemale-1", "BlackFemale-1"],
		[["e2mission14", "m14 - SHero3"], "Black", "BlackFemale-4", "BlackFemale-4"],
		[["e2mission22_53", "m22 - SHero1"], "Black", "BlackMale-2", "BlackMale-2"],
		[["e2mission43", "m43 - Devourer1"], "White", "Devourer", "Devourer1"],
		[["e2mission23", "m23 - Pale Reaper"], "White", "Devourer", "Devourer2"],
		[["e2mission34_44_54", "m34 - Fighter3"], "White", "Fighter", "Fighter3"],
	],
	[
		[["e2mission13", "m13 - Kobold Elder"], "Red", "Kobold", "KoboldElder"],
		[["e2mission43", "m43 - CHero1"], "Red", "RedFemale-1", "RedFemale-1"],
		[["e2mission13", "m13 - Hero Red 1 Boss"], "Red", "RedMaleWarrior-4", "RedMaleWarrior-4"],
		[["e2mission23", "m23 - KHero1"], "Blue", "BlueFishFemale-1", "BlueFishFemale-1"],
		[["e2mission34_44_54", "m54 - Lamia Warlock"], "Blue", "Lamia", "LamiaWarlock"],
		[["e2mission33", "m33 - Lamia Warlord"], "Blue", "Lamia", "LamiaWarlord"],
		[["e2mission42", "m42 - VHero4"], "Green", "GreenMale-1", "GreenMale-1"],
		[["e2mission12_52", "m52 - Keeper"], "Green", "GreenMale-4", "GreenMale-4"],
		[["e2mission31_41_51", "m41 - Trapped"], "Black", "BlackMaleWarrior-2", "BlackMaleWarrior-2"],
		[["e2mission43", "m43 - SHero4-1-Mad"], "Black", "BlackMaleWarrior-3", "BlackMaleWarrior-3"],
		[["e2mission43", "m43 - Female Fighter"], "Black", "Fighter", "FighterFemale"],
		[["e2mission43", "m43 - Devourer3 (Boss)"], "White", "Devourer", "Devourer3"],
		[["e2mission43", "m43 - Enchanter3 (in dungeon)"], "White", "Enchanter", "Enchanter3"],
		[["e2mission43", "m43 - Fighter3"], "White", "Fighter", "Fighter3"],
		[["e2mission43", "m43 - Sorceror3"], "White", "Sorcerer", "Sorcerer3"],
	],
]
## The first duel of a run comes from these: at its level and life the survey's
## player won all sixteen duels, as against the first opponents of rules 15.
const GENTLE := [
	"m11 - Bee Warrior", "m21 - Stink Rat", "m11 - Fingus Spitting", "m21 - River Halo",
	"m41 - Bronze Abomination", "m21 - Bat", "m21 - Gibberling", "m13 - Spirit Wizard",
	"m31 - Aviak Scout", "m52 - Mantis Scribe 2", "m12 - Fingus Carnivorous", "m13 - Mechos Bronze",
	"m43 - Male Fighter", "m41 - Pteros", "m13 - Vampire Bat", "m13 - Orc Guard",
	"m42 - Disease Rat",
]
## Guardians also carry the level and life at which they were measured to be as
## hard as the act's older ones.
const GUARDIANS := [
	[
		[["e2mission31_41_51", "m41 - Worm Queen"], "Black", "Worm", "MechWurm", 3, 19],
		[["e2mission13", "m13 - Bee Hive Boss"], "Green", "Bee", "BeeMother", 4, 21],
		[["e2mission33", "m33 - Ogre King"], "Red", "Ogre", "OgreKing", 2, 18],
		[["e2mission43", "m43 - Dragon"], "Blue", "Dragon", "DragonBlack", 6, 28],
		[["e2mission14", "m14 - Walking Horror"], "Black", "Horror", "HorrorWalking", 3, 22],
		[["e2mission42", "m42 - Gargantuan Fingus"], "Green", "Fingus", "FingusGargantuan", 3, 26],
	],
	[
		[["e2mission23", "m23 - Mother Tick"], "Green", "Tick", "TickMother", 7, 30],
		[["e2mission24_32", "m24 - Red Dragon"], "Blue", "Dragon", "DragonRed", 5, 32],
		[["e2mission34_44_54", "m44 - Blue Dragon"], "Blue", "Dragon", "DragonBlue", 6, 36],
		[["e2mission12_52", "m52 - Evil Eye Mother"], "Green", "EvilEye", "EvilEyeMother", 5, 34],
		[["e2mission24_32", "m24 - Cyclop"], "Red", "Cyclop", "Cyclop", 5, 28],
	],
	[[["e2mission34_44_54", "m54 - White Lord"], "White", "Lord", "WhiteLord", 7, 45]],
]
## Rules 17: who stands at the last gate. White Lord, or the hero of another
## race's campaign, who came the same way and was there first. The campaigns end
## before these four carry a finished book, so each brings one made from the
## original game's own duel books, and what a traveller gathers on the road:
## inscriptions and a champion. Level and life are those at which finished books
## won about as often against each (expedition_run_bench.gd, --finales).
const WHITE_LORD := "m54 - White Lord"
const FINALS := [
	{"source": ["e2mission34_44_54", WHITE_LORD], "level": 7, "life": 45},
	{"source": ["e2mission21", "m21 - Avatar"], "faction": "Red", "level": 15, "life": 60,
		"cards": ["ORSH", "ORSH", "ORSH", "ORGD", "ORGD", "ORGD", "ORGD", "OREL", "OREL", "ZAPP", "ZAPP", "ZAPP", "FRWA", "GEYS", "GEYS", "JYHD"],
		"skills": {"MSTR": 0, "SUPR": 1, "PRVD": 0, "CONC": 0}, "specialization": "RORT",
		"marks": {"ORGD": ["death:sting"], "ORSH": ["cast:insight"], "ZAPP": ["cast:burst"]}, "champion": {"card": "ORGD", "power": 3, "toughness": 3, "flags": ["Trample", "NSS"]}},
	{"source": ["e2mission31_41_51", "m31 - Avatar"], "faction": "Blue", "level": 13, "life": 60,
		"cards": ["AVSC", "AVSC", "AVSC", "AVMK", "AVMK", "AVAS", "AVAS", "AVEL", "AVEL", "LSUS", "LSUS", "AWAK", "AWAK", "CLNP", "HUNG", "MGHT"],
		"skills": {"MSTR": 0, "SUPR": 0, "REGN": 0, "PRVD": 1, "CONC": 0}, "specialization": "UAVC",
		"marks": {"AVSC": ["cast:insight"], "AVAS": ["cast:sting"], "AVEL": ["cast:lash"]}, "champion": {"card": "AVSC", "power": 3, "toughness": 3, "flags": ["FS"]}},
	{"source": ["e2mission42", "m41 - Avatar"], "faction": "Black", "level": 11, "life": 55,
		"cards": ["MCWO", "MCWO", "MCWO", "MNHP", "MNHP", "MNHP", "HOPR", "HOPR", "MXHP", "ENFL", "ENFL", "JRRG", "JRRG", "TWEN", "TWEN", "OVRL"],
		"skills": {"MSTR": 1, "SUPR": 1, "CONC": 1, "PRVD": 0}, "specialization": "CEXC",
		"marks": {"MCWO": ["death:sting"], "MNHP": ["cast:insight"], "HOPR": ["death:brood"]}, "champion": {"card": "HOPR", "power": 3, "toughness": 3, "flags": ["FS"]}},
	{"source": ["e2mission11", "m11 - Start Hero"], "faction": "Green", "level": 12, "life": 55,
		"cards": ["TNSA", "TNSA", "TNSA", "TANT", "TANT", "TANT", "GRTN", "GRTN", "ANTN", "SPFG", "SPFG", "MNDP", "MNDP", "MNTP", "MNTP", "STWO"],
		"skills": {"MSTR": 0, "SUPR": 0, "REGN": 0, "CONC": 0, "PRVD": 0}, "specialization": "GTRL",
		"marks": {"TANT": ["death:brood"], "TNSA": ["cast:insight"], "GRTN": ["cast:quake"]}, "champion": {"card": "TANT", "power": 3, "toughness": 4, "flags": ["Trample"]}},
]
## Beyond the last gate: the keeper of the Portal, and the Pale before her.
const KEEPER := {"source": ["e2mission34_44_54", "m44 - Diamanda"], "level": 7, "life": 40}
## Rules 19: the Lady of Dragons. Her campaign script gives every creature she
## summons to her enemy and her campaign book holds none that attack, so finished
## books beat her nearly unhurt. She brings a book of her own instead, with the
## great dragons of all four colours and creatures from beyond the Portal. She is
## the hidden last duel: a finished book should lose to her far more often than
## it wins. Her Unsummons and Aviaks hurt every enemy creature because books of
## many cheap creatures otherwise ran her down before the fifth round. Each trial
## makes her stronger (ELExpeditionTrials.harden).
const LADY_ID := "m44 - Diamanda (dragons)"
const LADY := {"level": 12, "life": 75,
	"cards": ["AVAS", "AVAS", "AVAS", "AVAS", "OUD2", "OUD2", "OUD2", "OUD2", "SMWB", "SMWB", "BUDG", "RDDG", "BLDG", "GRDG", "UNSM", "UNSM", "UNSM", "UNSM", "BNSH"],
	"marks": {"OUD2": ["cast:insight"], "AVAS": ["cast:quake"], "BUDG": ["cast:quake"], "RDDG": ["cast:quake"], "UNSM": ["cast:burst", "cast:sting"]},
	"champion": {"card": "OUD2", "power": 2, "toughness": 2, "flags": ["Trample", "NSS"]}}
## Rules 20: one level and a little life more. Of the same finished books about a
## quarter fewer get past her; with a stronger champion too, hardly any did,
## which is too much. Everything else is as in LADY.
const LADY_ROUSED := {"level": 13, "life": 80}
const PALE_LEVEL := 7
const PALE_LIFE := 34
## Guardians whose battle script listens to the difficulty of the game.
const WRATHFUL := [WHITE_LORD, "m44 - Diamanda"]
static var forced_finale := -1

## The Pale lead few duels at first and most of them at the end.
const CAST_WEIGHTS := [
	{"Red": 3, "Blue": 3, "Green": 3, "Black": 3, "White": 1},
	{"Red": 3, "Blue": 3, "Green": 3, "Black": 3, "White": 3},
	{"Red": 3, "Blue": 3, "Green": 3, "Black": 3, "White": 5},
]
## The duel rooms of an eight-floor act; floor 0 is a duel offered by an event.
const CAST_ORDER := [
	["fight", 1], ["fight", 1], ["fight", 1], ["fight", 2], ["fight", 3], ["elite", 3],
	["fight", 5], ["fight", 5], ["elite", 5], ["elite", 7], ["elite", 0], ["elite", 0],
]

## Small packages reinforce the original encounter's identity. They do not
## replace a campaign spellbook wholesale, add free creatures, or change boss
## scripts. Early fights keep gentle curves; persistent damage starts in Act II.
const TACTICS := [
	{"id": "brood", "requires": ["BEWK"], "faction": "Green", "act": 1,
		"anchors": ["BEWK", "BEWR", "BEQN", "MOBE"], "races": ["Bee"],
		"cards": ["BEWK", "UPGD", "BEQN", "BEWR", "STWO", "MOBE"],
		"title": ["Bees", "Пчёлы"],
		"hint": ["Vital bee swarms grow stronger around their queens and support creatures. Remove that support before the swarm fills the field.", "Рой Виталов крепнет вокруг королев и поддерживающих созданий. Уберите поддержку, пока пчёлы не заполнили поле."]},
	{"id": "grove", "requires": ["TNSA", "UPGD"], "faction": "Green", "act": 1,
		"anchors": ["TNSA", "TANT", "GRTN", "ANTN"], "races": ["Treant"],
		"cards": ["TNSA", "UPGD", "TANT", "BLSS", "GRTN", "VTLY"],
		"title": ["Treants", "Древни"],
		"hint": ["Vital treants can regenerate for ether. Count the enemy's spare ether before trading away your attackers.", "Древни Виталов могут регенерировать за эфир. Перед разменом проверьте, сколько эфира осталось у противника."]},
	{"id": "venom", "requires": ["SWSN"], "faction": "Green", "act": 2,
		"anchors": ["GRSN", "TRSN", "SWSN", "LASN"], "races": ["Snake"],
		"cards": ["SWSN", "SPBA", "TRSN", "UPGD", "TRAD", "THIF"],
		"title": ["Snakes", "Змеи"],
		"hint": ["Vital Tree and Swamp Snakes poison heroes they hit. Block the hit, or remove Snake Venom afterward.", "Древесные и болотные змеи Виталов отравляют героев, которых ранят. Заблокируйте удар или снимите Змеиный яд после него."]},
	{"id": "offering", "requires": ["CANV"], "faction": "Green", "act": 1,
		"anchors": ["CAFG", "SPFG", "GIFG", "GRFG"], "races": ["Fingus"],
		"cards": ["CAFG", "CANV", "SPFG", "SYMB", "SPLK", "BLSS"],
		"title": ["Fingus", "Фингусы"],
		"hint": ["Force of Sacrifice turns a Vital creature into healing, damage and another spell. Remove valuable sacrifices before the enemy can use them.", "Сила жертвоприношения превращает создание Виталов в лечение, урон и новое заклинание. Уничтожайте ценные жертвы до ритуала."]},
	{"id": "raiders", "requires": ["STRG"], "faction": "Red", "act": 1,
		"anchors": ["STRT", "DRAT", "PRAT", "DMRT", "KBWR", "KBGD", "KBEL"], "races": ["Rat", "Kobold"],
		"cards": ["KBWR", "STRG", "DRAT", "CLIG", "KBEL", "PRAT"],
		"title": ["Rats and Kobolds", "Крысы и кобольды"],
		"hint": ["Chaot rats and kobolds become dangerous with power spells. Trade early, before a small attacker gains a large advantage.", "Крысы и кобольды Хаотов опасны под усиливающими чарами. Разменивайтесь раньше, пока небольшой боец не получил большое преимущество."]},
	{"id": "cinder", "requires": ["ZAPP"], "faction": "Red", "act": 1,
		"anchors": ["ORSH", "ORGD", "ORWR", "OREL", "GROG", "OGKN", "CCLP"], "races": ["Orc", "Ogre", "Cyclope"],
		"cards": ["ORSH", "ZAPP", "COMT", "CLIG", "ORGD", "FRBL"],
		"title": ["Orcs and Ogres", "Орки и людоеды"],
		"hint": ["Chaot fire and lightning can strike your hero directly. A line of creatures alone will not protect low life.", "Огонь и молнии Хаотов бьют прямо по герою. Одних созданий на поле мало, если здоровья осталось немного."]},
	{"id": "night", "requires": ["BATT", "WEAK"], "faction": "Red", "act": 1,
		"anchors": ["BATT", "GBAT", "VBAT", "NWLF", "SHWL"], "races": ["Bat", "Wolf"],
		"cards": ["BATT", "WEAK", "NWLF", "STRG", "GBAT", "WNFL"],
		"title": ["Bats and Wolves", "Летучие мыши и волки"],
		"hint": ["Chaot bats fly over ground blockers while weakening spells spoil your defenses. Keep a flying defender or a damage spell ready.", "Летучие мыши Хаотов обходят наземных защитников, а ослабляющие чары мешают обороне. Приберегите летуна или наносящее урон заклинание."]},
	{"id": "sky", "requires": ["SPWR"], "faction": "Blue", "act": 1,
		"anchors": ["RVHL", "SEHL", "SWHL", "AVAS", "AVMK", "AVSC", "AVEL"], "races": ["Halo", "Aviak"],
		"cards": ["RVHL", "SPWR", "AVMK", "CLNP", "SEHL", "AVAS"],
		"title": ["Aviaks and Halos", "Авиаки и нимбы"],
		"hint": ["Spirit of War makes Kinet flyers Restless. They do not rest after attacking, so expect them to block your reply.", "Дух Войны делает летунов Кинетов неутомимыми. Они не отдыхают после атаки и могут блокировать ваш ответный удар."]},
	{"id": "tide", "requires": ["LSUS"], "faction": "Blue", "act": 1,
		"anchors": ["GBBR", "GBGN", "GBIN"], "races": ["Gibberling"],
		"cards": ["GBBR", "LSUS", "GBIN", "STAT", "UNSM", "SPWR"],
		"title": ["Gibberlings", "Гибберлины"],
		"hint": ["Kinet gibberlings attack when your creatures return to hand. Avoid putting all your ether into one enhanced blocker.", "Гибберлины Кинетов атакуют, когда ваших созданий возвращают в руку. Не вкладывайте весь эфир в одного усиленного защитника."]},
	{"id": "spirits", "requires": ["WTLK"], "faction": "Blue", "act": 2,
		"anchors": ["WRSP", "SHSP", "CLSP", "WZSP"], "races": ["Spirit"],
		"cards": ["WRSP", "WTLK", "SHSP", "SPWR", "WZSP", "CLSP"],
		"title": ["Spirits", "Призраки"],
		"hint": ["Water Link returns a fallen Kinet spirit to play. Remove the enchantment first, or send the creature somewhere other than the graveyard.", "Водная Связь возвращает павшего призрака Кинетов в игру. Сначала снимите чары или уберите создание, не отправляя его в могильник."]},
	{"id": "repair", "requires": ["REPR"], "faction": "Black", "act": 1,
		"anchors": ["BRAB", "IRAB", "STAB", "BRMC", "IRMC", "STMC"], "races": ["Abomination", "Mechos"],
		"cards": ["BRAB", "REPR", "IRAB", "RPST", "BRMC", "BDEX"],
		"title": ["Mechos and Repair", "Мехосы и ремонт"],
		"hint": ["Synthet Repair returns a fallen creature to hand and damages your hero. Removing creatures from the graveyard can deny it a target.", "Ремонт Синтетов возвращает павшее создание в руку и ранит вашего героя. Удаление созданий из могильника лишает его цели."]},
	{"id": "augment", "requires": ["TWEN"], "faction": "Black", "act": 1,
		"anchors": ["MNHP", "HOPR", "MXHP", "SMVL", "BGVL", "PTRS", "RFPT"], "races": ["Hopper", "Velos", "Pteros"],
		"cards": ["MNHP", "TWEN", "HOPR", "CLFR", "BGVL", "QKFX"],
		"title": ["Hoppers and Velos", "Прыгуны и колесники"],
		"hint": ["Enhanced Synthet machines can become unblockable through Cloak of Fear. Keep an answer to their enchantments as well as their bodies.", "Усиленные машины Синтетов могут стать неблокируемыми под Маской Ужаса. Готовьтесь убирать не только создания, но и их чары."]},
	{"id": "toxin", "requires": ["WETX"], "faction": "Black", "act": 2,
		"anchors": ["MCWO", "MCWU", "MCWY", "CTMN", "SWMN", "RZMN"], "races": ["Wurm", "Worm", "Cutter"],
		"cards": ["MCWO", "WETX", "MCWU", "PRFY", "TPLF", "CLFR"],
		"title": ["Worms and Toxins", "Черви и токсины"],
		"hint": ["Synthet toxins keep hurting your hero while machines attack. Remove the hero enchantments early, or press for a quick finish.", "Токсины Синтетов продолжают ранить героя, пока машины атакуют. Снимайте чары с героя раньше или торопитесь закончить бой."]},
]

## Returns a duel player specification for side 1. Arena and optional script
## keys are battle options. Health and mana levels are tuned to the run.
static func build(profile: ELProfile, kind: String, floor: int, seed: int, varied_guardians := false, met: Array[String] = [], tactical := false, floors_per_act := 6, cast: Array = []) -> Dictionary:
	if profile == null or profile.id != "el2" or kind not in ["fight", "elite", "boss"]: return {}
	floors_per_act = maxi(1, floors_per_act)
	var index := maxi(0, floor - 1)
	@warning_ignore("integer_division")
	var act := clampi(index / floors_per_act, 0, BOSSES.size() - 1)
	# New routes have room for more events. Stretch the old strength curve
	# across them rather than accidentally escalating the late floors twice.
	@warning_ignore("integer_division")
	var offset := mini(5, (index % floors_per_act) * 6 / floors_per_act)
	var arena_roll := (seed >> 9) ^ floor
	var chosen: Array = []
	if not cast.is_empty(): chosen = _cast(int(cast[0]), act, kind, int(cast[1]), cast.size() > 2)
	if kind == "boss" and not chosen.is_empty() and chosen[0][0] != BOSSES[act]:
		var guardian := _opponent(profile, chosen[0][0], arena_roll)
		if not guardian.is_empty():
			guardian.level = chosen[0][4]
			guardian.health = chosen[0][5]
			return guardian
	if kind == "boss":
		# A different seed bit from the one that chooses the opening side.
		if cast.is_empty() and varied_guardians and act < ALTERNATE_BOSSES.size() and (seed & 0x100) != 0:
			var choice: Array = ALTERNATE_BOSSES[act]
			var alternate := _opponent(profile, choice[0], arena_roll)
			if not alternate.is_empty():
				alternate.level = choice[1]
				alternate.health = choice[2]
				return alternate
		var boss := _opponent(profile, BOSSES[act], arena_roll)
		if boss.is_empty(): return {}
		boss.health = BOSS_HEALTH[act]
		boss.level = BOSS_LEVELS[act]
		boss.script_variables = BOSS_VARIABLES[act].duplicate()
		# The final expedition boss keeps his original spells and wards. The
		# campaign's gentler script setting gives a drafted book time to act.
		if act == BOSSES.size() - 1: boss.script_difficulty = 0
		return boss
	var elite := kind == "elite"
	var pool: Array = ELITES[act] if elite else FIGHTS[act]
	var random := RandomNumberGenerator.new()
	random.seed = seed ^ (floor * 0x9e3779b9)
	var first := random.randi_range(0, pool.size() - 1)
	var fresh: Array = []
	var repeats: Array = []
	for i in pool.size():
		var source: Array = pool[(first + i) % pool.size()]
		if source[1] in met: repeats.append(source)
		else: fresh.append(source)
	fresh.append_array(repeats)
	if not chosen.is_empty(): fresh = chosen.map(func(entry: Array) -> Array: return entry[0])
	for source: Array in fresh:
		var opponent := _opponent(profile, source, arena_roll)
		if opponent.is_empty(): continue
		@warning_ignore("integer_division")
		opponent.level = 1 + 2 * act + offset / 3 + int(elite)
		opponent.health = (14 + 8 * act if elite else 10 + 6 * act) + offset
		return apply_tactics(profile, opponent, kind, act + 1, offset, seed) if tactical else opponent
	return {}

## Whether an opponent is one of the four heroes who come to the last gate.
static func rival(id: String) -> bool:
	return FINALS.any(func(entry: Dictionary) -> bool: return entry.has("faction") and entry.source[1] == id)

static func last_guardian(id: String) -> bool:
	return FINALS.any(func(entry: Dictionary) -> bool: return final_id(entry) == id)

static func final_id(entry: Dictionary) -> String: return entry.source[1] + (" (last gate)" if entry.has("cards") else "")

## Which of FINALS a journey ends with: nobody meets the hero of their own race.
static func finale_of(run_seed: int, faction: String) -> int:
	if forced_finale >= 0: return forced_finale
	var able := range(FINALS.size()).filter(func(index: int) -> bool: return str(FINALS[index].get("faction", "")) != faction)
	var random := RandomNumberGenerator.new()
	random.seed = run_seed ^ 0x17f17a1e
	return able[random.randi_range(0, able.size() - 1)]

static func finale(profile: ELProfile, run_seed: int, faction: String, arena_roll: int) -> Dictionary:
	return _named(profile, FINALS[finale_of(run_seed, faction)], arena_roll)

## `rules`: from 19 on with her own book in place of the campaign's.
static func keeper(profile: ELProfile, arena_roll: int, rules := ELExpeditionRun.SAVE_VERSION) -> Dictionary:
	var result := _named(profile, KEEPER, arena_roll)
	if result.is_empty() or rules < 19: return result
	if LADY.cards.any(func(code: String) -> bool: return ELCatalog.rule(profile, code).is_empty()): return result
	result.id = LADY_ID
	var lady := LADY.merged(LADY_ROUSED, true) if rules >= 20 else LADY
	result.level = lady.level
	result.health = lady.life
	result.cards.assign(lady.cards)
	for key: String in ["marks", "champion"]: result[key] = lady[key].duplicate(true)
	for key: String in ["scripts", "script_difficulty"]: result.erase(key)
	return result

static func _named(profile: ELProfile, entry: Dictionary, arena_roll: int) -> Dictionary:
	var guardian := _opponent(profile, entry.source, arena_roll, entry if entry.has("cards") else {})
	if guardian.is_empty(): return {}
	guardian.level = entry.level
	guardian.health = entry.life
	# Older journeys know the same heroes by other books.
	if entry.has("cards"): guardian.id = final_id(entry)
	for key: String in ["marks", "champion"]:
		if entry.has(key): guardian[key] = entry[key].duplicate(true)
	if guardian.has("scripts"): guardian.script_difficulty = 0
	return guardian

## One of the Pale who stand between the last gate and the Portal.
static func pale(profile: ELProfile, run_seed: int, slot: int, arena_roll: int) -> Dictionary:
	var pool: Array = ROSTER_ELITES[2].filter(func(entry: Array) -> bool: return entry[1] == "White")
	var random := RandomNumberGenerator.new()
	random.seed = run_seed ^ 0x17a1e001
	var first := random.randi_range(0, pool.size() - 1)
	for index in pool.size():
		var foe := _named(profile, {"source": pool[(first + slot + index) % pool.size()][0], "level": PALE_LEVEL, "life": PALE_LIFE}, arena_roll)
		if not foe.is_empty(): return foe
	return {}

static func known_script(profile: ELProfile, name: String) -> bool:
	return not ".." in name and not profile.script_bytes(name).is_empty()

## Rules 16 cast the whole run at once from its seed alone, so the opponent of a
## room depends on neither the path nor the order in which rooms are inspected.
## Returns the entries a room should try, the intended one first; the rest stand
## in where an incomplete installation lacks a map.
## `saved` keeps the heroes of the last gate (FINALS) out of earlier rooms.
static func _cast(run_seed: int, act: int, kind: String, slot: int, saved := false) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = run_seed ^ 0x5ca1ab1e
	var figures := {}
	var guardians: Array = []
	for chapter in GUARDIANS.size():
		var order: Array = GUARDIANS[chapter].duplicate()
		for index in range(order.size() - 1, 0, -1):
			var other := random.randi_range(0, index)
			var held: Array = order[index]
			order[index] = order[other]
			order[other] = held
		guardians.append(order)
		figures[order[0][3]] = 1
	if kind == "boss": return guardians[act]
	for chapter in act + 1:
		var lines := {}
		var counts := {}
		var floor_now := -1
		var beside := {}
		var numbers := {"fight": 0, "elite": 0}
		for place: Array in CAST_ORDER:
			if place[1] != floor_now: beside = {}
			floor_now = place[1]
			var pool: Array = ROSTER_ELITES[chapter] if place[0] == "elite" else ROSTER_FIGHTS[chapter]
			if chapter == 0 and place[1] == 1: pool = pool.filter(func(entry: Array) -> bool: return entry[0][1] in GENTLE)
			if saved: pool = pool.filter(func(entry: Array) -> bool: return not rival(entry[0][1]))
			var order := _by_preference(pool, figures, lines, counts, beside, CAST_WEIGHTS[chapter], random)
			var entry: Array = order[0]
			if chapter == act and place[0] == kind and numbers[kind] == slot: return order
			numbers[place[0]] += 1
			figures[entry[3]] = int(figures.get(entry[3], 0)) + 1
			lines[entry[2]] = int(lines.get(entry[2], 0)) + 1
			counts[entry[1]] = int(counts.get(entry[1], 0)) + 1
			beside[entry[1]] = true
	return []

## A pool from the most to the least welcome entry: a figure the run has not
## shown, a faction not standing beside it on the same floor, a creature line new
## to the act, then the faction that has had the smallest share so far.
static func _by_preference(pool: Array, figures: Dictionary, lines: Dictionary, counts: Dictionary, beside: Dictionary, weights: Dictionary, random: RandomNumberGenerator) -> Array:
	var share := {}
	for faction: String in weights: share[faction] = (int(counts.get(faction, 0)) + random.randf()) / float(weights[faction])
	var rated: Array[Array] = []
	for entry: Array in pool:
		rated.append([int(figures.get(entry[3], 0)), int(beside.has(entry[1])), int(lines.get(entry[2], 0)), float(share[entry[1]]), random.randf(), entry])
	rated.sort_custom(func(a: Array, b: Array) -> bool:
		for part in 5:
			if a[part] != b[part]: return a[part] < b[part]
		return false)
	return rated.map(func(row: Array) -> Array: return row[5])

## The original opponent remains the source of visuals, skills and signature
## creatures. This pure transformation is also used by the asset-free checks.
static func apply_tactics(profile: ELProfile, opponent: Dictionary, kind: String, act: int, offset: int, seed: int) -> Dictionary:
	if profile == null or profile.id != "el2" or opponent.is_empty(): return opponent
	if kind not in ["fight", "elite"] or opponent.has("scripts"): return opponent
	# Keep the opening duel familiar. A quarter of other ordinary opponents
	# also retain their campaign plan, so every encounter is not a variant.
	if kind == "fight" and ((act == 1 and offset == 0) or ((seed >> 5) & 3) == 0): return opponent
	var original: Array = opponent.get("cards", [])
	if original.size() < 4: return opponent
	var faction := str(opponent.get("faction", ""))
	var pool: Array[Dictionary] = []
	var best_score := -1
	for plan: Dictionary in TACTICS:
		if plan.faction != faction or int(plan.act) > act: continue
		var score := _tactic_score(profile, original, plan)
		if score > best_score:
			pool.clear()
			best_score = score
		if score == best_score: pool.append(plan)
	if pool.is_empty(): return opponent
	var random := RandomNumberGenerator.new()
	random.seed = seed ^ 0x34d7e61b
	var first := random.randi_range(0, pool.size() - 1)
	for i in pool.size():
		var plan: Dictionary = pool[(first + i) % pool.size()]
		var cards := _reinforced_cards(profile, original, faction, plan, kind, act, random)
		if cards.is_empty(): continue
		var result := opponent.duplicate(true)
		result.cards = cards
		var language := int(_russian(profile))
		result.strategy_id = plan.id
		result.strategy_title = plan.title[language]
		result.strategy_hint = plan.hint[language]
		return result
	return opponent

static func _tactic_score(profile: ELProfile, cards: Array, plan: Dictionary) -> int:
	var score := 0
	var seen := {}
	for code: String in cards:
		if seen.has(code): continue
		seen[code] = true
		if code in plan.anchors: score += 3
		var creature: Dictionary = profile.table("CombatCreatures").get(code, {})
		if creature.get("Race", "") in plan.races: score += 1
	return score

static func _reinforced_cards(profile: ELProfile, original: Array, faction: String, plan: Dictionary, kind: String, act: int, random: RandomNumberGenerator) -> Array[String]:
	var cards: Array[String] = []
	var unavailable: Array[String] = []
	cards.assign(original)
	var spells := profile.table("CombatSpells")
	var protected := {}
	var signatures := {}
	var original_creatures := 0
	for index in cards.size():
		var code: String = cards[index]
		if spells.get(code, {}).get("Class", "") != "Creature": continue
		original_creatures += 1
		# Retain one copy of every original creature, including a unique boss
		# support or unusual faction creature. Keep the encounter recognisable.
		if not signatures.has(code):
			signatures[code] = true
			protected[index] = true
	@warning_ignore("integer_division")
	var limit := mini(cards.size() / 2, 3 + int(kind == "elite") + int(act == 3))
	var changed := {}
	var creatures := original_creatures
	var minimum_creatures := mini(original_creatures, maxi(4, ceili(original_creatures * 0.5)))
	for incoming: String in plan.cards:
		if changed.size() >= limit: break
		if not ELDuelCosts.spell_allowed(profile, incoming, faction) or ELCatalog.rule(profile, incoming).is_empty(): continue
		if spells[incoming].get("Use", "+") != "+": continue
		if cards.count(incoming) >= ELDuelCosts.EL2_COPIES: continue
		# Act I additions never require more than three ether. The hero's
		# existing late cards stay in place; new content does not clog its draw.
		if ELEncyclopaedia.cost(profile, incoming) > 3 + 2 * (act - 1): continue
		var is_creature: bool = spells[incoming].get("Class", "") == "Creature"
		var preferred: Array[int] = []
		var fallback: Array[int] = []
		for index in cards.size():
			if protected.has(index) or changed.has(index) or cards[index] == incoming: continue
			var was_creature: bool = spells.get(cards[index], {}).get("Class", "") == "Creature"
			if was_creature and not is_creature and creatures <= minimum_creatures: continue
			# Do not make the early game slower by replacing a cheap creature
			# with a higher-cost one while preserving an expensive duplicate.
			if was_creature and is_creature and ELEncyclopaedia.cost(profile, cards[index]) <= 2 and ELEncyclopaedia.cost(profile, incoming) > 2: continue
			fallback.append(index)
			if was_creature == is_creature: preferred.append(index)
		var slots := preferred if not preferred.is_empty() else fallback
		if slots.is_empty(): continue
		var slot: int = slots[random.randi_range(0, slots.size() - 1)]
		var was_creature: bool = spells.get(cards[slot], {}).get("Class", "") == "Creature"
		creatures += int(is_creature) - int(was_creature)
		cards[slot] = incoming
		changed[slot] = true
	# Do not promise an interaction in the scouting hint if an incomplete
	# installation could not supply its essential spell.
	for required: String in plan.requires:
		if required not in cards: return unavailable
	# A tactic must change at least two draws to earn its scouting label.
	if changed.size() < 2: return unavailable
	return cards

static func _russian(profile: ELProfile) -> bool:
	return ELRemakeText.language(profile) == "ru"

## `book`, where given, is what the opponent brings instead of the map's own
## cards, skills and specialization.
static func _opponent(profile: ELProfile, source: Array, arena_roll: int, book := {}) -> Dictionary:
	var map := ELAdventureMap.new()
	if not map.load_map(profile, source[0]): return {}
	var variants: Dictionary = map.mobs.get(source[1], {})
	var mob: Dictionary = variants.get(1, {})
	if mob.is_empty(): return {}
	var shape := String(mob.attrs.get("shape", ""))
	var shape_row: Dictionary = profile.table("Shapes").get(shape, {})
	var faction := String(shape_row.get("Color", ""))
	if not ELCatalog.faction_known(profile, faction): return {}
	var cards: Array[String] = []
	for spell: Dictionary in ELXml.children(ELXml.child(mob, "deck"), "spell"):
		var code := String(spell.attrs.get("code", ""))
		if ELCatalog.rule(profile, code).is_empty(): return {}
		cards.append(code)
	if not book.is_empty(): cards.assign(book.cards)
	if cards.is_empty() or cards.any(func(code: String) -> bool: return ELCatalog.rule(profile, code).is_empty()): return {}
	var skills := {}
	for skill: Dictionary in ELXml.children(ELXml.child(mob, "skills"), "skill"):
		skills[String(skill.attrs.type)] = int(skill.attrs.level)
	if not book.is_empty(): skills = book.skills.duplicate()
	var arena := ("White" if not book.is_empty() else faction) + ".001"
	# White Lord begins offstage in the campaign. Keep the Expedition finale
	# in his citadel, whoever waits there, and use the source terrain for placed
	# opponents elsewhere.
	if source != BOSSES.back() and book.is_empty():
		for placed: Dictionary in map.objects:
			if placed.name != source[1] or placed.group not in ["heroes", "np_heroes"]: continue
			if placed.x < 0 or placed.y < 0: continue
			arena = ELAdventureEncounter.second_terrain_arena(map, Vector2i(placed.x, placed.y), arena_roll)
			break
	if not profile.table("CombatSceneDB").has(arena): arena = "Green.001"
	var opponent := {
		"id": source[1], "title": profile.text(mob.attrs.get("ElkName", source[1])),
		"faction": faction, "hero": ELCatalog.default_hero(profile, faction), "shape": shape,
		"kind": "hero" if mob.attrs.get("IsHero", "0") == "1" else "monster",
		"cards": cards, "skills": skills, "specialization": String(book.get("specialization", mob.attrs.get("Spec", "NONE"))),
		"arena": arena,
	}
	var script := String(mob.attrs.get("Script", ""))
	if not script.is_empty(): opponent.scripts = [{"name": script, "side": 1}]
	return opponent
