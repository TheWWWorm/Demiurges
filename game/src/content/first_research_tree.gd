class_name ELFirstResearchTree
extends RefCounted
## Etherlords I research. Keep editor slots separate from the on-screen
## placement of forks, joins and stacks within each tier.
const PRICE := [30, 35, 45, 50, 70]
const NEED := [0, 60, 165, 300, 400]

## The sketches show these cards below tier I. They are part of the
## starting book and do not consume research slots.
const STARTER_STRIP := {
	"Red": ["STRT", "FRWA", "ZAPP", "LSST"],
	"Blue": ["AVSC", "LSUS", "TGSK", "LSDS"],
	"Green": ["SPFG", "TIWR", "MNDP", "SHCL"],
	"Black": ["MCWO", "JRRG", "ENFL", "TWEN"],
}

## The editor compares tiers with the original player sketches. These
## five spells have no sketch tier, but are part of the current trees.
const OUTSIDE_SKETCH := ["BRGR", "BLKD", "PALN", "SMVL", "BGVL"]

## First row is tier I. A line reads from prerequisite to unlock. A card
## repeated after different parents can be unlocked by any one of them.
const BANNERS := {
	"Red": [
		{"name": "Fire and Ash", "layers": [
			"---- ---- BROT ---- PLMR WHAS ----",
			"ERQA WNFL ---- BASO ---- ---- LGST",
			"---- CTST SNOV CNBL RIFT FLIC CLIG",
			"TREM ---- ---- ---- DSIG ANHL FRBL",
			"---- RNST FRST COMT ---- ---- ----",
		], "lines": [
			"ERQA TREM RNST", "WNFL TREM", "SNOV FRST",
			"BROT BASO CNBL", "PLMR BASO", "RIFT DSIG ANHL",
			"WHAS FLIC", "LGST CLIG FRBL COMT",
		]},
		{"name": "Ether and Beasts", "layers": [
			"---- GEYS KBGD ---- DRAT PRAT ----",
			"---- ---- KBSH KBEL DMRT BRGR GBAT",
			"---- VOLC ---- KBWR GROG ---- BATT",
			"MNBR ---- MNST ---- OGKN SMOK VBAT",
			"MNBN ETCH MNVR ---- CCLP ---- ----",
		], "lines": [
			"GEYS VOLC MNBR MNBN ETCH", "VOLC MNST MNVR ETCH", "KBGD KBSH KBWR",
			"KBGD KBEL KBWR", "GROG OGKN CCLP", "GROG SMOK",
			"DRAT PRAT DMRT", "PRAT BRGR", "GBAT BATT VBAT",
		]},
		{"name": "Walls and Orcs", "layers": [
			"---- WLBR ---- ---- ---- JYHD RIOT",
			"WLMG RKWL ASST ORSH ORGD CRBL WEAK",
			"WLLV SLWL NWLF ORWR OREL STRG BLKD",
			"WLIF ---- ---- ---- ---- ---- ----",
			"---- ---- SHWL ---- ---- IMML ----",
		], "lines": [
			"WLBR WLMG WLLV WLIF", "WLBR RKWL SLWL", "WLBR ASST",
			"NWLF SHWL", "ORSH ORGD ORWR", "ORGD OREL",
			"JYHD CRBL STRG IMML", "RIOT WEAK",
		]},
	],
	"Black": [
		{"name": "Reality and Walls", "layers": [
			"PWTP RECL ---- WLIL ---- BRMC",
			"BRRL NOIS ---- PHWL STMC IRMC",
			"INCR LSPC WLDG WLDT IRRT WETX",
			"LQRL TRLB WLBL ---- MDNS ----",
			"TPLF MDWP ---- ---- ---- STTX",
		], "lines": [
			"PWTP BRRL INCR LQRL TPLF", "RECL NOIS LSPC TRLB MDWP", "WLDG WLBL",
			"WLIL PHWL WLDT", "IRRT MDNS", "BRMC IRMC STMC",
			"IRMC WETX STTX",
		]},
		{"name": "Machines", "layers": [
			"MNHP MCWU BDEX REPR ---- ----",
			"HOPR MCWY PTRS RPST SLRP BRAB",
			"MXHP CTMN RFPT SCBR PRFY IRAB",
			"ENAL SWMN ENRG QKFX FMFI ----",
			"WKHR RZMN ---- RBRT MLFI STAB",
		], "lines": [
			"MNHP HOPR MXHP", "MCWU MCWY", "PTRS RFPT",
			"CTMN ENAL", "CTMN SWMN RZMN", "CTMN ENRG",
			"REPR BDEX", "REPR RPST SCBR QKFX RBRT", "SCBR FMFI MLFI",
			"REPR SLRP", "BRAB IRAB STAB",
		]},
		{"name": "Gas and Illusions", "layers": [
			"---- ---- DISM ---- DELS SMVL",
			"BRMZ DRGS IMMB DWND REDR BGVL",
			"IRMZ DPGS FRGS CLON PALN CLFR",
			"STMZ SFGS ---- EXIL ---- OVRL",
			"---- ---- ---- ---- ---- ALST",
		], "lines": [
			"BRMZ IRMZ STMZ", "DISM DRGS FRGS SFGS", "DRGS DPGS SFGS",
			"DISM IMMB", "DISM DWND", "CLON EXIL",
			"DELS REDR PALN", "SMVL BGVL", "CLFR OVRL ALST",
		]},
	],
	"Green": [
		{"name": "Rites and Mantis", "layers": [
			"SNRG MNTP ---- ---- LSHE ---- ----",
			"---- ---- ---- ---- SYMB ---- MNTS",
			"SNCR MNDW MNTX SPWB HEAL GLDT MTSC",
			"---- ---- ENLH ---- ---- ---- ----",
			"SNHG CHNL ---- ---- GRHE ---- MTPT",
		], "lines": [
			"SNRG SNCR SNHG", "MNTP MNDW CHNL", "MNTP MNTX ENLH",
			"LSHE SYMB SPWB ENLH", "SYMB HEAL GRHE", "MNTS GLDT",
			"MNTS MTSC MTPT",
		]},
		{"name": "Wings and Broods", "layers": [
			"CMBN ---- SPLK MAHO CAFG BEWR ----",
			"TRAD SACR CANV MYHO ---- BEWK TIWK",
			"ETTD BEHD CRIV HRCN GIFG MOBE MOTI",
			"---- BHWR ---- TWST ---- BEQN TIQN",
			"CLSN BHMO ---- FRNT GRFG ---- ----",
		], "lines": [
			"CMBN SACR TRAD ETTD CLSN", "SPLK SACR CANV ETTD", "BEHD BHWR BHMO",
			"CRIV TWST FRNT", "HRCN TWST", "MAHO MYHO",
			"CAFG GIFG GRFG", "BEWR BEWK MOBE BEQN", "TIWK MOTI TIQN",
		]},
		{"name": "Forest", "layers": [
			"TNSA TANT ---- ---- ---- UPGD ---- ----",
			"ANTN GRTN ---- DRFR THIF BLSS SPBA ----",
			"LASN GRSN ENVM ---- DOMN HAST ENWO STWO",
			"MNTH TRSN ---- ANFR ---- ---- ---- ASLT",
			"FTDS SWSN ---- ---- ---- ---- ---- VTLY",
		], "lines": [
			"TNSA TANT GRTN ANTN", "ENVM TRSN SWSN", "GRSN TRSN",
			"LASN TRSN", "DRFR ANFR", "UPGD THIF BLSS HAST DOMN",
			"UPGD SPBA BLSS", "HAST ENWO STWO ASLT VTLY",
		]},
	],
	"Blue": [
		{"name": "Mind and Tides", "layers": [
			"---- ---- BLNC ---- FOGG ---- BANN",
			"CURS MALS ---- RVHL ICST HUNG ----",
			"ENFR AWAK JUST SEHL UNSM ---- AMNS",
			"MDBL ---- ---- SWHL ---- RVHG ----",
			"FRWN ---- STSI SPTR GRUN CRHG ----",
		], "lines": [
			"ENFR MDBL FRWN", "AWAK MDBL", "BLNC JUST",
			"RVHL SEHL SWHL SPTR", "FOGG ICST UNSM GRUN", "FOGG HUNG RVHG CRHG",
			"BANN AMNS",
		]},
		{"name": "Walls and Air", "layers": [
			"---- ---- WLAR ---- AVMK AVAS",
			"---- ---- WLBZ ---- AVEL LMWA",
			"HOAM WLWD WLFC FDBK ---- LMMN",
			"FLOD CNAR ---- ---- LMWD LMWK",
			"---- ERBN AREL EREL FREL WTEL",
		], "lines": [
			"HOAM FLOD ERBN", "HOAM CNAR ERBN", "WLAR WLBZ WLWD",
			"WLBZ WLFC", "AVMK AVEL", "AVAS AVEL",
			"LMWA LMMN LMWD", "LMMN LMWK",
		]},
		{"name": "Spirits and Dragons", "layers": [
			"GBBR ---- WRSP FURY ---- ---- SCSK ----",
			"GBIN COPL SHSP CLSP ---- SGHT MGHT SHSK",
			"GBGN SPWR WZSP ---- ---- CLNP ---- SHFR",
			"---- ---- CHCM ---- ---- ---- PSBR ----",
			"RDDG BLDG ---- GRDG BUDG DECN AILK WTLK",
		], "lines": [
			"GBBR GBIN GBGN", "GBIN SPWR", "WRSP COPL",
			"WRSP SHSP WZSP", "WRSP CLSP WZSP", "CHCM RDDG",
			"CHCM BLDG", "CHCM GRDG", "CHCM BUDG",
			"SGHT CLNP DECN", "SCSK MGHT PSBR AILK", "SCSK SHSK SHFR WTLK",
		]},
	],
}

## Before version 3, banner spending was inferred from the current prices.
## Keep just the old price groups by banner index (all peoples together)
## to reconstruct those totals once when loading an earlier game.
const VERSION_2 := [
	{
		20: "DRAT BATT BROT WEAK BASO MNHP MCWU RECL REPR RPST BEWK TIWK BEWR THIF MNTP AVMK WLAR CLNP FOGG HOAM",
		30: "PRAT NWLF BRGR ASST RIOT HOPR MCWY SLRP SCBR ENRG BEQN TIQN MAHO CMBN MNTX AVAS WLBZ CNAR SGHT FURY",
		45: "DMRT GBAT STRG WHAS CNBL MXHP BRMC LSPC ALST QKFX BDEX MOBE MYHO MNTS MNDW SPLK AVEL WLWD PSBR AILK FDBK AWAK",
		60: "SHWL SMOK PLMR OVRL IRMC CLON ENAL RBRT MNTH MOTI HAST MTSC FTDS WLFC CHCM DECN",
		120: "VBAT ANHL STMC MLFI FMFI ASLT MTPT BUDG RDDG BLDG GRDG",
	},
	{
		20: "KBWR ORSH KBSH JYHD KBGD SMVL DWND DRGS IRRT DISM TNSA CAFG LSHE UPGD DRFR HEAL RVHL BLNC HUNG SCSK SHFR",
		30: "KBEL MNBR CRBL ORGD MNBN BGVL PTRS DPGS WLDT PALN TANT SYMB CANV SACR SEHL LMMN SHSK FLOD ENFR",
		45: "ORWR MNST ETCH BLKD BRMZ RFPT WETX MDNS FRGS REDR GRTN GIFG ENWO ANFR ETTD SPWB LMWA RVHG ICST JUST SPTR",
		60: "GROG OREL IMML IRMZ SFGS PRFY ANTN STWO TWST SWHL LMWD WTLK STSI",
		120: "OGKN MNVR CCLP STMZ STTX TPLF GRFG VTLY GRHE LMWK CRHG WTEL",
	},
	{
		20: "WLMG WLBR ERQA LGST GEYS BRAB WLIL IMMB PWTP CLFR GRSN SNRG TRSN BLSS GLDT GBBR WRSP UNSM CURS MGHT",
		30: "RKWL SLWL SNOV WNFL FLIC PHWL INCR NOIS DELS BRRL LASN SNCR TRAD HRCN CRIV SPBA GBIN SHSP MALS SPWR BANN COPL",
		45: "WLLV CLIG TREM DSIG VOLC CTST IRAB WLDG CTMN EXIL TRLB BEHD DOMN SWSN ENLH CHNL GBGN CLSP FRWN AMNS MDBL",
		60: "WLIF RIFT COMT STAB WLBL SWMN LQRL BHWR SNHG ENVM CLSN WZSP GRUN ERBN",
		120: "FRST RNST FRBL WKHR RZMN MDWP BHMO FRNT FREL EREL AREL",
	},
]
## The spells the nodes of the earlier ruleset taught (its version 1: the
## original's unused ResearchTree with the remake's Kinet branch), by node ID.
## Only for saves made with it.
const VERSION_1 := {
	0: "ERQA WNFL",
	1: "DRAT PRAT DMRT",
	2: "RIOT BASO BRGR BROT",
	3: "KBSH ORSH PLMR",
	4: "WLBR",
	5: "RKWL ASST",
	6: "KBGD ORGD BLKD",
	7: "BATT GBAT",
	8: "CNBL WHAS",
	9: "GEYS MNBR",
	10: "WLMG WLLV",
	11: "RIFT FLIC DSIG",
	12: "VBAT",
	13: "VOLC MNST",
	14: "ANHL LGST SNOV CTST",
	15: "KBEL OREL WEAK",
	16: "MNVR MNBN",
	17: "NWLF SHWL",
	18: "KBWR ORWR STRG",
	19: "COMT RNST",
	20: "CLIG FRBL",
	21: "GROG OGKN CCLP",
	22: "SLWL WLIF SMOK ETCH",
	23: "JYHD IMML CRBL",
	24: "TREM FRST",
	25: "MCWU MCWY",
	26: "DRGS FRGS",
	27: "PWTP BRRL ENRG",
	28: "SMVL BGVL BDEX REPR",
	29: "IMMB PALN",
	30: "PTRS RFPT",
	31: "BRMC IRMC STMC DISM DWND",
	32: "NOIS PRFY",
	33: "WLIL PHWL WLDT",
	34: "DPGS SFGS",
	35: "SCBR RPST EXIL",
	36: "SLRP ENAL",
	37: "IRRT MDNS",
	38: "BRMZ IRMZ STMZ",
	39: "CLFR DELS CLON",
	40: "MNHP HOPR MXHP MDWP",
	41: "INCR LQRL",
	42: "WLDG WLBL",
	43: "BRAB IRAB STAB",
	44: "WETX STTX",
	45: "MLFI FMFI RBRT QKFX",
	46: "OVRL ALST",
	47: "CTMN SWMN RZMN",
	48: "TPLF REDR",
	49: "WKHR",
	50: "MNTP MNTX SACR",
	51: "MAHO MYHO",
	52: "SNRG SPLK",
	53: "TRAD CMBN",
	54: "BLSS SPBA",
	55: "TNSA TANT GRTN ANTN DRFR",
	56: "LSHE SYMB CANV",
	57: "CAFG GIFG GRFG",
	58: "MNDW CHNL ETTD",
	59: "MNTS MTSC MTPT",
	60: "GRSN LASN",
	61: "SNCR SNHG",
	62: "BEWR BEWK MOBE BEQN",
	63: "HEAL SPWB",
	64: "STWO ENWO DOMN CRIV",
	65: "CLSN",
	66: "TRSN SWSN",
	67: "GLDT ANFR",
	68: "BEHD BHWR BHMO",
	69: "ENLH ASLT",
	70: "TIWK TIQN MOTI",
	71: "FTDS ENVM MNTH",
	72: "TWST HRCN FRNT",
	73: "HAST GRHE VTLY",
	74: "WLAR FOGG",
	75: "AVAS AVMK",
	76: "SCSK CLNP",
	77: "BANN CURS MALS",
	78: "WLBZ WLWD",
	79: "BLNC HUNG",
	80: "AVEL SGHT",
	81: "GBBR GBIN GBGN",
	82: "FLOD CNAR HOAM",
	83: "LMMN LMWA",
	84: "SHSK MGHT",
	85: "AMNS AWAK ENFR",
	86: "UNSM FURY ERBN",
	87: "LMWD LMWK SPWR",
	88: "WLFC SHFR",
	89: "MDBL FRWN FDBK",
	90: "SHSP WRSP COPL",
	91: "ICST SPTR",
	92: "RVHL SEHL",
	93: "RVHG CRHG",
	94: "CLSP WZSP AILK",
	95: "WTLK PSBR",
	96: "JUST STSI SWHL",
	97: "AREL EREL FREL WTEL",
	98: "GRUN DECN",
	99: "CHCM",
	100: "BLDG BUDG GRDG RDDG",
}
static var _people := {}

## Card parents are local to a banner. Empty means the tier alone suffices.
static func banners(color: String) -> Array:
	return build_banners(color, BANNERS.get(color, []))

## A local mode may supply a separate graph without modifying campaign data.
static func build_banners(color: String, sources: Array) -> Array:
	if not _people.has(color):
		var result: Array = []
		for source: Dictionary in sources:
			var spells := {}
			var columns := 0
			for layer in source.layers.size():
				var places: PackedStringArray = source.layers[layer].split(" ")
				columns = maxi(columns, places.size())
				for column in places.size():
					var code := places[column]
					if code == "----": continue
					var parents: Array[String] = []
					var children: Array[String] = []
					spells[code] = {"code": code, "layer": layer, "column": column, "banner": result.size(),
						"parents": parents, "children": children}
			for line: String in source.lines:
				var steps := line.split(" ")
				for i in range(1, steps.size()):
					spells[steps[i]].parents.append(steps[i - 1])
					spells[steps[i - 1]].children.append(steps[i])
			result.append({"name": source.name, "spells": spells, "columns": columns})
		_people[color] = result
	return _people[color]

## A spell's place in its people's banners, or empty for another people's.
static func place(color: String, code: String) -> Dictionary:
	for banner: Dictionary in banners(color):
		if banner.spells.has(code): return banner.spells[code]
	return {}
