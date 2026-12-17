class_name ELFirstResearchTree
extends RefCounted
## The spells of the optional research ruleset (ELFirstResearch): three
## banners of five layers for each people of the first game, every spell its
## shops sell in exactly one place. A remake design. Spells are placed by
## what they do and by their rarity: simple starters in layer I, a theme's
## tools in II, cards that need a plan in III, strong ones in IV, and what is
## still wanted late in a game in V. Lines run from small creatures to large.
## Points for a spell, by its layer. A further copy costs double the last.
const PRICE := [20, 30, 45, 60, 120]
## Points in a banner that open each of its layers.
const NEED := [0, 60, 160, 300, 480]
const COLUMNS := 6
## Each layer is a row of six places, the first layer first; "----" is empty
## (or a line passes there). `lines`: each spell needs the one before it.
const BANNERS := {
	"Red": [
		{"name": "Vermin and Night", "layers": [
			"DRAT BATT BROT WEAK BASO ----",
			"PRAT ---- NWLF BRGR ASST RIOT",
			"DMRT GBAT ---- STRG WHAS CNBL",
			"---- ---- SHWL SMOK PLMR ----",
			"---- VBAT ANHL ---- ---- ----",
		], "lines": ["DRAT PRAT DMRT", "BATT GBAT VBAT", "NWLF SHWL"]},
		{"name": "Warbands", "layers": [
			"KBWR ORSH KBSH JYHD KBGD ----",
			"KBEL ---- MNBR CRBL ORGD MNBN",
			"---- ORWR MNST ETCH BLKD ----",
			"GROG OREL ---- IMML ---- ----",
			"OGKN ---- MNVR CCLP ---- ----",
		], "lines": ["KBWR KBEL", "ORSH ORWR OREL", "MNBR MNST MNVR", "GROG OGKN"]},
		{"name": "Fire and Storm", "layers": [
			"WLMG WLBR ERQA LGST GEYS ----",
			"---- RKWL SLWL SNOV WNFL FLIC",
			"WLLV CLIG TREM DSIG VOLC CTST",
			"WLIF ---- RIFT COMT ---- ----",
			"---- FRST RNST FRBL ---- ----",
		], "lines": ["WLMG WLLV WLIF"]},
	],
	"Black": [
		{"name": "Machines", "layers": [
			"MNHP MCWU RECL REPR RPST ----",
			"HOPR MCWY ---- SLRP SCBR ENRG",
			"MXHP BRMC LSPC ALST QKFX BDEX",
			"OVRL IRMC CLON ENAL RBRT ----",
			"---- STMC MLFI FMFI ---- ----",
		], "lines": ["MCWU MCWY", "MNHP HOPR MXHP", "RECL LSPC", "BRMC IRMC STMC"]},
		{"name": "Saurians and Gas", "layers": [
			"SMVL DWND DRGS IRRT DISM ----",
			"BGVL PTRS DPGS ---- WLDT PALN",
			"BRMZ RFPT WETX MDNS FRGS REDR",
			"IRMZ SFGS ---- PRFY ---- ----",
			"STMZ ---- STTX TPLF ---- ----",
		], "lines": ["SMVL BGVL", "DRGS DPGS", "PTRS RFPT", "IRRT MDNS", "BRMZ IRMZ STMZ", "WETX STTX"]},
		{"name": "Broken Reality", "layers": [
			"BRAB WLIL IMMB PWTP CLFR ----",
			"---- PHWL INCR NOIS DELS BRRL",
			"IRAB WLDG CTMN EXIL TRLB ----",
			"STAB WLBL SWMN LQRL ---- ----",
			"---- WKHR RZMN MDWP ---- ----",
		], "lines": ["WLIL PHWL", "BRAB IRAB STAB", "CTMN SWMN RZMN", "WLDG WLBL"]},
	],
	"Green": [
		{"name": "Swarm and Mantis", "layers": [
			"BEWK TIWK BEWR THIF MNTP ----",
			"BEQN TIQN MAHO CMBN ---- MNTX",
			"MOBE ---- MYHO MNTS MNDW SPLK",
			"MNTH MOTI HAST MTSC FTDS ----",
			"---- ---- ASLT MTPT ---- ----",
		], "lines": ["BEWK BEQN MOBE", "TIWK TIQN MOTI", "MAHO MYHO", "MNTP MNDW", "MNTS MTSC MTPT"]},
		{"name": "Forest", "layers": [
			"TNSA CAFG LSHE UPGD DRFR HEAL",
			"TANT ---- SYMB CANV SACR ----",
			"GRTN GIFG ENWO ANFR ETTD SPWB",
			"ANTN ---- STWO TWST ---- ----",
			"---- GRFG VTLY GRHE ---- ----",
		], "lines": ["TNSA TANT GRTN ANTN", "CAFG GIFG GRFG"]},
		{"name": "Serpents and Eyes", "layers": [
			"GRSN SNRG TRSN BLSS GLDT ----",
			"LASN SNCR TRAD HRCN CRIV SPBA",
			"BEHD ---- DOMN SWSN ENLH CHNL",
			"BHWR SNHG ENVM CLSN ---- ----",
			"BHMO ---- FRNT ---- ---- ----",
		], "lines": ["GRSN LASN", "SNRG SNCR SNHG", "BEHD BHWR BHMO"]},
	],
	"Blue": [
		{"name": "Sky", "layers": [
			"AVMK WLAR CLNP FOGG HOAM ----",
			"AVAS WLBZ CNAR SGHT FURY ----",
			"AVEL WLWD PSBR AILK FDBK AWAK",
			"---- WLFC CHCM DECN ---- ----",
			"---- BUDG RDDG BLDG GRDG ----",
		], "lines": ["WLAR WLBZ WLWD WLFC", "AVMK AVAS AVEL"]},
		{"name": "Tides", "layers": [
			"RVHL BLNC HUNG SCSK SHFR ----",
			"SEHL LMMN ---- SHSK FLOD ENFR",
			"---- LMWA RVHG ICST JUST SPTR",
			"SWHL LMWD ---- WTLK STSI ----",
			"---- LMWK CRHG WTEL ---- ----",
		], "lines": ["RVHL SEHL SWHL", "SCSK SHSK", "LMMN LMWA LMWD LMWK", "HUNG RVHG CRHG"]},
		{"name": "Spirits and Elements", "layers": [
			"GBBR WRSP UNSM CURS MGHT ----",
			"GBIN SHSP MALS SPWR BANN COPL",
			"GBGN CLSP FRWN AMNS MDBL ----",
			"---- WZSP GRUN ERBN ---- ----",
			"---- FREL EREL AREL ---- ----",
		], "lines": ["GBBR GBIN GBGN", "WRSP SHSP CLSP WZSP"]},
	],
}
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

## A people's banners: [{name, spells: {code: {code, layer, column, after, banner}}}].
static func banners(color: String) -> Array:
	if not _people.has(color):
		var result: Array = []
		for source: Dictionary in BANNERS.get(color, []):
			var spells := {}
			for layer in source.layers.size():
				var places: PackedStringArray = source.layers[layer].split(" ")
				for column in places.size():
					if places[column] != "----": spells[places[column]] = {"code": places[column], "layer": layer, "column": column, "after": "", "banner": result.size()}
			for line: String in source.lines:
				var steps := line.split(" ")
				for i in range(1, steps.size()): spells[steps[i]].after = steps[i - 1]
			result.append({"name": source.name, "spells": spells})
		_people[color] = result
	return _people[color]

## A spell's place in its people's banners; empty for another people's.
static func place(color: String, code: String) -> Dictionary:
	for banner: Dictionary in banners(color):
		if banner.spells.has(code): return banner.spells[code]
	return {}
