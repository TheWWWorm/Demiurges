class_name ELAllodsEffects
extends RefCounted
## What the optional cards show and sound like. Evil Islands' own effects come
## first (FX and the tables after it). CAST, ABILITIES, TRIGGERS and ARRIVALS
## name the host's effects, there in both editions, that stand in when the
## mounted EI files lack something. The same tables drive the ordinary sound,
## precache and hit timing paths. A rune inherits the spell's cues but binds
## them to the actual resolved sites.
const Data = preload("res://src/allods/data.gd")
const CAST := {
	"IS01": ["RedFireStream"], "IS02": ["RedZap"], "IS03": ["GreenDamage"],
	"IS04": ["Fireball", "FireballExpl"], "IS05": ["RedLightning"], "IS06": ["Restless"],
	"IS07": ["NegAttack"], "IS08": ["GainLife"], "IS09": ["PosEnchantment"],
	"IS10": ["Ublockable"], "IS11": ["Draw"], "IS12": ["RedLightning"],
	"IS13": ["BlackRedirect"], "IS14": ["Draw"], "IS15": ["CantUntap"],
	"IS16": ["GainMana"], "IS17": ["Draw"], "IS18": ["Disenchant", "GainLife"],
	"IS19": ["Disenchant", "GreenDamage"], "IS20": ["Disenchant", "Draw"],
	"IE01": ["PosDefence"], "IE02": ["PosRune"], "IE03": ["PosAttack", "PosDefence"],
	"IE04": ["PosEnchantment"], "IE05": ["CantAttack"], "IE06": ["Restless", "PosAttack"],
	"IE07": ["PosAttack"], "IE08": ["PosRune"], "IE09": ["NegAttack"],
	"IE10": ["CantUntap"], "IE11": ["NegEnchantment"], "IE12": ["PosDefence"],
	"IE13": ["PosDefence"], "IE14": ["PosEnchantment"], "IE15": ["PosEnchantment"],
	"IE16": ["Regeneration"], "IE17": ["Draw"], "IE18": ["NegRune"],
	"IE19": ["Ublockable"], "IE20": ["PosEnchantment"],
	"IL06": ["BlueFeedback"], "IL07": ["BlackDeath"], "IL08": ["BlackSummon"],
	"IL09": ["Draw", "GainLife"], "IL10": ["Ublockable", "Draw"],
	"IL11": ["PosRune"], "IL12": ["PosAttack", "NegRune"],
}
const ABILITIES := {
	"IE08": [["HuntersArrow", "line"]], "IC20": [["RedZap", "line"]],
}
const TRIGGERS := {
	"IE03": ["RedLightning"], "IE14": ["RedLightning"], "IE15": ["RedDamage"],
	"IL12": ["LoseLife"], "IC15": ["BlackDamage"],
}
const ARRIVALS := {
	"IC03": "BlackDeath", "IC08": "GreenDamage", "IC13": "RedDamage",
	"IC22": "BlackDamage", "IC23": "RedLightning", "IC27": "RedDamage",
	"IC29": "BlackDeath", "IL04": "BlackDamage",
}

## Evil Islands' own effects, drawn and heard from the mounted archives. The
## names below join the host's effect list (extend), so the usual hit timing
## and bindings apply to them.
##  do: how ELAllodsParticles plays it     hit: frames (30 a second) until the
##  results show     cast, fly, land: sounds     stock: the host's effect whose
##  sound fills in for a missing one     parts: [emitter type, size, seconds,
##  delay, options]     apart: thins the trail of a flight
const FX := {
	"ei:arrow": {"do": "throw", "type": 0x2011, "size": 1.5, "star": 0x2041, "star_size": 1.6, "hit": 18, "hue": "fire",
		"cast": "firearrow/start", "fly": "firearrow/circle", "land": "firearrow/end", "stock": "RedFireStream"},
	"ei:rick": {"do": "throw", "type": 0x204e, "size": 2.2, "star": 0x2041, "star_size": 1.5, "burst": 0x2002, "burst_size": 0.9, "hit": 21, "hue": "violet", "reach": 3.5,
		"cast": "firearrow/start", "fly": "firearrow/circle", "land": "fireball/end", "stock": "BlackDeath"},
	"ei:spark": {"do": "throw", "type": 0x204e, "size": 1.5, "star": 0x2041, "star_size": 1.1, "fit": true, "hit": 5, "hue": "violet", "reach": 2.5,
		"cast": "firearrow/start", "land": "firearrow/end", "stock": "BlackDamage"},
	"ei:fireball": {"do": "throw", "type": 0x2000, "size": 0.75, "burst": 0x2002, "burst_size": 1.5, "hit": 21, "hue": "fire", "glow": 9.0, "reach": 5.0, "fade": 16,
		"cast": "fireball/start", "fly": "fireball/circle", "land": "fireball/end", "stock": "Fireball"},
	"ei:splash": {"do": "wear", "parts": [[0x2041, 1.1, 0.3, 0.68]], "hit": 21, "hue": "fire"},
	"ei:acid": {"do": "throw", "type": 0x2012, "size": 0.62, "apart": 2.6, "star": 0x2042, "star_size": 1.5, "hit": 18, "hue": "acid",
		"cast": "acidray/start", "fly": "acidray/circle", "land": "acidray/end", "stock": "GreenDamage"},
	"ei:acid-breath": {"do": "throw", "type": 0x2012, "size": 0.95, "apart": 2.0, "star": 0x2042, "star_size": 2.2, "hit": 18, "hue": "acid", "glow": 7.0, "reach": 4.0,
		"cast": "acidray/start", "fly": "acidray/circle", "land": "acidray/end", "stock": "GreenDamage"},
	"ei:acid-column": {"do": "ground", "parts": [[0x200c, 1.0, -1.0, 0.0, {"thick": 1.4}]], "hit": 12, "hue": "acid", "glow": 6.0, "lamp": true, "fade": 24,
		"cast": "acidcolumn/start", "stock": "GreenDamage"},
	"ei:bolt": {"do": "bolt", "power": 5.0, "ticks": 8, "spark": 1.2, "hit": 4, "hue": "storm", "reach": 4.0,
		"cast": "lightning/start", "stock": "RedLightning"},
	"ei:curse": {"do": "bolt", "power": 7.0, "ticks": 11, "red": true, "hit": 5, "hue": "red", "reach": 4.0, "fade": 18,
		"cast": "lightning/start", "stock": "BlackDeath"},
	"ei:sky": {"do": "sky", "power": 7.0, "size": 2.0, "sky": 20.0, "hit": 5, "hue": "storm", "reach": 6.0, "fade": 16,
		"cast": "invokelight/start", "stock": "RedLightning"},
	"ei:fog": {"do": "cloud", "type": 0x2007, "size": 2.5, "secs": 1.5, "hit": 18, "hue": "acid",
		"cast": "poison/start", "stock": "GreenDamage"},
	"ei:fireworks": {"do": "ground", "parts": [[0x2009, 1.7, 1.6, 0.0, {"lift": 0.5, "rate": 1.8, "thick": 1.7}]], "hit": 14, "hue": "violet", "glow": 7.0, "lamp": true, "fade": 40,
		"cast": "firework/2", "land": "firework/end", "stock": "RedZap"},
	"ei:flames": {"do": "wear", "parts": [[0x2003, 0.9, 0.7]], "hit": 8, "hue": "fire", "glow": 6.0, "lamp": true, "fade": 20,
		"cast": "firewall/start", "stock": "RedDamage"},
	"ei:heal": {"do": "wear", "parts": [[0x2006, 1.6, -1.0]], "hit": 18, "hue": "star", "lamp": true, "fade": 40,
		"cast": "healing/start", "stock": "GainLife"},
	"ei:strength": {"do": "wear", "parts": [[0x201b, 7.0, -1.0, 0.0, {"thick": 1.8}]], "hit": 14, "hue": "gold",
		"cast": "strengthen/start", "stock": "PosAttack"},
	"ei:weaken": {"do": "wear", "parts": [[0x201b, -14.0, -1.0, 0.0, {"thick": 2.0}]], "hit": 8, "hue": "gold",
		"cast": "weaken/start", "stock": "NegAttack"},
	"ei:amulet": {"do": "wear", "parts": [[0x2023, 7.0, -1.0, 0.0, {"thick": 1.8}]], "hit": 14, "hue": "red",
		"cast": "lichdom/start", "stock": "PosAttack"},
	"ei:claw": {"do": "wear", "parts": [[0x2022, 7.0, -1.0, 0.0, {"thick": 1.8}], [0x202c, 1.0, 1.0]], "hit": 14, "hue": "rose",
		"cast": "charm/start", "stock": "GainMana"},
	"ei:cold": {"do": "wear", "parts": [[0x2025, 9.0, -1.0, 0.0, {"thick": 1.8}], [0x204a, 1.2, 1.4]], "hit": 14, "hue": "storm",
		"cast": "slow/start", "stock": "CantUntap"},
	"ei:paralyse": {"do": "wear", "parts": [[0x201f, 9.0, -1.0, 0.0, {"thick": 1.8}], [0x201f, 7.0, -1.0, 0.25, {"thick": 1.8}]], "hit": 14, "hue": "rose",
		"cast": "stun/start", "stock": "CantUntap"},
	"ei:haste": {"do": "wear", "parts": [[0x204b, 0.75, 1.2, 0.0, {"around": 0.75, "turn": 0.2}]], "hit": 8, "hue": "red",
		"cast": "speed/start", "stock": "Restless"},
	"ei:slow": {"do": "wear", "parts": [[0x204a, 0.75, 1.2, 0.0, {"around": 0.75, "turn": -0.03}]], "hit": 8, "hue": "storm",
		"cast": "slow/start", "stock": "NegRune"},
	"ei:teleport": {"do": "ground", "parts": [[0x2019, 0.65, 1.1]], "hit": 14, "hue": "violet", "lamp": true, "fade": 34,
		"cast": "teleport/start", "stock": "PosEnchantment"},
	"ei:unseen": {"do": "ground", "veil": true, "parts": [[0x2018, -1.1, -1.0]], "hit": 10, "hue": "pale",
		"cast": "invisibility/start", "stock": "Ublockable"},
	"ei:clairvoyance": {"do": "ground", "parts": [[0x2018, 1.8, -1.0], [0x2018, -1.8, -1.0, 0.75]], "hit": 0, "hue": "violet",
		"cast": "clairvoyence/start", "stock": "Draw"},
	"ei:vision": {"do": "ground", "parts": [[0x2018, -1.8, -1.0]], "hit": 0, "hue": "pale",
		"cast": "visionfog/start", "stock": "Draw"},
	"ei:dead": {"do": "ground", "parts": [[0x2018, 1.2, -1.0]], "hit": 0, "hue": "violet",
		"cast": "lichdom/start", "stock": "Ublockable"},
	"ei:unnoticed": {"do": "ground", "parts": [[0x2018, 1.2, -1.0]], "hit": 0, "hue": "violet",
		"cast": "comprehend/start", "stock": "Ublockable"},
	"ei:raise": {"do": "ground", "parts": [[0x2019, -0.65, 1.1], [0x2018, 1.4, -1.0]], "hit": 0, "hue": "violet", "lamp": true, "fade": 34,
		"cast": "lichdom/start", "stock": "BlackSummon"},
	"ei:dispel": {"do": "wear", "parts": [[0x201a, 1.0, 0.8, 0.0, {"rate": 7, "thick": 2.0}]], "hit": 10, "hue": "violet",
		"cast": "antimagic/start", "stock": "Disenchant"},
	"ei:antimagic": {"do": "wear", "parts": [[0x201a, 1.0, 1.4, 0.0, {"rate": 7, "thick": 2.0}]], "hit": 10, "hue": "gold",
		"cast": "antimagic/start", "stock": "PosDefence"},
	"ei:hide": {"do": "wear", "parts": [[0x2016, 1.4, 1.1, 0.0, {"rate": 6, "thick": 1.8}]], "hit": 10, "hue": "storm",
		"cast": "lightsheild/start", "stock": "PosRune"},
	"ei:bones": {"do": "wear", "parts": [[0x2015, 1.4, 1.1, 0.0, {"rate": 6, "thick": 1.8}]], "hit": 10, "hue": "acid",
		"cast": "poisonshield/start", "stock": "PosDefence"},
	"ei:gear": {"do": "wear", "parts": [[0x202d, 1.0, 1.0]], "hit": 10, "hue": "gold",
		"cast": "enlarge/end", "stock": "PosEnchantment"},
	"ei:chisel": {"do": "wear", "parts": [[0x2020, 7.0, -1.0, 0.0, {"thick": 1.8}], [0x202d, 1.0, 0.8, 0.3]], "hit": 0, "hue": "gold",
		"cast": "tools/metal", "stock": "Draw"},
	"ei:crossbow": {"do": "wear", "parts": [[0x2026, 6.0, -1.0, 0.0, {"thick": 1.8}]], "hit": 10, "hue": "acid",
		"cast": "weapons/7", "stock": "PosRune"},
	"ei:shell": {"do": "wear", "parts": [[0x2024, 8.0, -1.0, 0.0, {"thick": 1.8}], [0x204a, 0.9, 1.0, 0.3]], "hit": 10, "hue": "acid",
		"cast": "shrink/start", "stock": "CantAttack"},
	"ei:cloak": {"do": "wear", "parts": [[0x2021, 6.0, -1.0, 0.0, {"thick": 1.8}], [0x2016, 1.2, 0.8, 0.3, {"rate": 6, "thick": 1.8}]], "hit": 10, "hue": "rose",
		"cast": "shapechange/start", "stock": "PosEnchantment"},
	"ei:toll": {"do": "wear", "parts": [[0x2023, -9.0, -1.0, 0.0, {"thick": 1.8}]], "hit": 4, "hue": "red",
		"cast": "lichdom/end", "stock": "LoseLife"},
	"ei:spear": {"do": "wear", "parts": [[0x202b, 1.0, 1.0], [0x2016, 1.0, 0.8, 0.5, {"rate": 6, "thick": 1.8}]], "hit": 14, "hue": "storm",
		"cast": "lightsheild/start", "stock": "PosDefence"},
	"ei:eagle": {"do": "wear", "parts": [[0x201b, 4.0, -1.0, 0.0, {"thick": 1.8}], [0x2043, 1.8, 0.2, 0.3, {"rate": 2}]], "hit": 6, "hue": "gold",
		"cast": "eaglesight/start", "stock": "PosDefence"},
	"ei:sight": {"do": "wear", "parts": [[0x201c, 4.0, -1.0, 0.0, {"thick": 1.8}], [0x2043, 1.8, 0.2, 0.3, {"rate": 2}]], "hit": 6, "hue": "storm",
		"cast": "infravision/start", "stock": "PosRune"},
	"ei:quiet": {"do": "wear", "parts": [[0x201e, 4.0, -1.0, 0.0, {"thick": 1.8}], [0x2043, 1.8, 0.2, 0.3, {"rate": 2}]], "hit": 6, "hue": "acid",
		"cast": "silence/start", "stock": "Ublockable"},
	"ei:feeble": {"do": "wear", "parts": [[0x2049, 1.2, 1.4]], "hit": 6, "hue": "violet",
		"cast": "feeblemind/start", "stock": "NegEnchantment"},
	"ei:regeneration": {"do": "wear", "parts": [[0x2048, 1.3, 1.4]], "hit": 6, "hue": "star",
		"cast": "regeneration/start", "stock": "Regeneration"},
	"ei:fence": {"do": "wear", "parts": [[0x2016, 1.6, 0.8, 0.0, {"rate": 6, "thick": 1.8}]], "hit": 6, "hue": "storm", "lamp": true, "fade": 24,
		"cast": "lightwall/circle", "stock": "PosEnchantment"},
	"ei:firewall": {"do": "wear", "parts": [[0x2017, 1.4, 0.8, 0.0, {"rate": 6, "thick": 1.8}]], "hit": 6, "hue": "fire", "lamp": true, "fade": 24,
		"cast": "firewall/start", "stock": "PosEnchantment"},
	"ei:link": {"do": "stream", "size": 1.2, "secs": 0.9, "hit": 24, "hue": "violet",
		"cast": "link/start", "land": "link/end", "stock": "BlackRedirect"},
	"ei:shock": {"do": "bolt", "power": 3.0, "ticks": 6, "spark": 1.0, "above": true, "hit": 4, "hue": "storm", "reach": 3.0,
		"cast": "lightning/start", "stock": "BlackDamage"},
	# The blows of BLOWS_EI. They cross the two steps between the fighters, so
	# they are small and quick, and none looks like another's.
	"ei:wisp-dart": {"do": "throw", "type": 0x2011, "size": 0.8, "star": 0x2041, "star_size": 0.9, "fit": true, "hit": 5, "hue": "fire", "reach": 2.5,
		"cast": "firearrow/start", "land": "firearrow/end", "stock": "RedFireStream"},
	"ei:harpy-fire": {"do": "throw", "type": 0x2011, "size": 1.2, "star": 0x2041, "star_size": 0.8, "burst": 0x2002, "burst_size": 0.45, "fit": true, "hit": 5, "hue": "fire", "reach": 2.5,
		"cast": "firearrow/start", "land": "firearrow/end", "stock": "RedFireStream"},
	"ei:eye-fire": {"do": "throw", "type": 0x2011, "size": 1.0, "apart": 0.6, "burst": 0x2002, "burst_size": 0.7, "fit": true, "hit": 5, "hue": "fire", "reach": 3.0,
		"cast": "fireball/start", "land": "fireball/end", "stock": "Fireball"},
	"ei:toad-spit": {"do": "throw", "type": 0x2012, "size": 0.4, "apart": 2.6, "star": 0x2042, "star_size": 0.9, "fit": true, "hit": 5, "hue": "acid", "reach": 2.5,
		"cast": "acidray/start", "land": "acidray/end", "stock": "GreenDamage"},
	"ei:shadow-acid": {"do": "throw", "type": 0x2012, "size": 0.5, "apart": 1.4, "star": 0x2042, "star_size": 0.7, "fit": true, "hit": 5, "hue": "acid", "reach": 2.5,
		"cast": "acidray/start", "land": "acidray/end", "stock": "GreenDamage"},
	"ei:dragon-acid": {"do": "throw", "type": 0x2012, "size": 0.75, "apart": 2.0, "star": 0x2042, "star_size": 1.5, "fit": true, "hit": 6, "hue": "acid", "reach": 4.0,
		"cast": "acidray/start", "land": "acidray/end", "stock": "GreenDamage"},
	"ei:curse-bolt": {"do": "bolt", "power": 4.0, "ticks": 6, "red": true, "hit": 4, "hue": "red", "reach": 3.0,
		"cast": "lightning/start", "stock": "BlackDeath"},
	"ei:bat-bolt": {"do": "bolt", "power": 2.0, "ticks": 5, "spark": 0.7, "fit": true, "hit": 4, "hue": "storm", "reach": 2.5,
		"cast": "lightning/start", "stock": "BlackDamage"},
	"ei:banshee-bolt": {"do": "bolt", "power": 3.5, "ticks": 7, "spark": 1.0, "fit": true, "hit": 4, "hue": "storm", "reach": 3.0,
		"cast": "lightning/start", "stock": "RedLightning"},
	"ei:mind-bolt": {"do": "bolt", "power": 1.5, "ticks": 9, "spark": 0.9, "fit": true, "hit": 4, "hue": "storm", "reach": 3.0,
		"cast": "lightning/start", "stock": "RedLightning"},
	"ei:horn-bolt": {"do": "bolt", "power": 2.5, "ticks": 5, "spark": 1.0, "fit": true, "hit": 2, "hue": "storm", "reach": 3.0,
		"cast": "lightning/start", "stock": "RedLightning"},
	"ei:dart": {"do": "missile", "size": 0.6, "thick": 1.6, "hit": 4, "land": "weapons/pierce/leather/1", "stock": "HuntersArrow"},
	"ei:quarrel": {"do": "missile", "size": 0.9, "thick": 1.2, "hit": 9, "cast": "weapons/8", "land": "weapons/pierce/leather/1", "stock": "HuntersArrow"},
	# Every creature arrives in this one: a stroke of lightning, and it stands
	# where that struck. "hit" is the frame of the stroke, "frames" the length
	# of the strokes and their light, both as in the host's summons. The last
	# stars drift off a little longer.
	"ei:summon": {"do": "storm", "power": 4.5, "bend": 9.0, "size": 0.5, "sky": 11.0, "hit": 12, "frames": 29, "hue": "violet", "glow": 1.0, "reach": 5.0, "light": 1.6,
		"cast": "weaken/end", "land": "invokelight/start"},
	# What a figure leaves as it dies. EI has no spell for these: the shapes
	# are its own, chosen for what the card gives.
	"ei:wisp-out": {"do": "wear", "parts": [[0x2043, 1.6, 0.2], [0x2024, -6.0, -1.0, 0.0, {"thick": 1.8}]], "hit": 0, "hue": "acid"},
	"ei:thaw": {"do": "wear", "parts": [[0x2025, -10.0, -1.0, 0.0, {"thick": 1.8}]], "hit": 0, "hue": "storm"},
	"ei:shade-out": {"do": "ground", "parts": [[0x2019, 0.9, 0.8]], "hit": 0, "hue": "violet"},
	"ei:shatter": {"do": "wear", "parts": [[0x202b, 0.8, 0.2], [0x2043, 1.8, 0.2]], "hit": 0, "hue": "storm"},
}

const CAST_EI := {
	"IS01": ["ei:arrow"], "IS02": ["ei:fireworks"], "IS03": ["ei:fog"], "IS04": ["ei:fireball"], "IS05": ["ei:bolt"],
	"IS06": ["ei:haste"], "IS07": ["ei:weaken"], "IS08": ["ei:heal"], "IS09": ["ei:teleport"], "IS10": ["ei:unseen"],
	"IS11": ["ei:clairvoyance"], "IS12": ["ei:sky"], "IS13": ["ei:link"], "IS14": ["ei:dead"], "IS15": ["ei:cold"],
	"IS16": ["ei:claw"], "IS17": ["ei:chisel"], "IS18": ["ei:dispel", "ei:heal"], "IS19": ["ei:acid"], "IS20": ["ei:dispel"],
	"IE01": ["ei:bones"], "IE02": ["ei:hide"], "IE03": ["ei:strength", "ei:spear"], "IE04": ["ei:gear"], "IE05": ["ei:shell"],
	"IE06": ["ei:haste", "ei:strength"], "IE07": ["ei:strength"], "IE08": ["ei:crossbow"], "IE09": ["ei:weaken"],
	"IE10": ["ei:paralyse"], "IE11": ["ei:feeble"], "IE12": ["ei:antimagic"], "IE13": ["ei:eagle"], "IE14": ["ei:fence"],
	"IE15": ["ei:firewall"], "IE16": ["ei:regeneration"], "IE17": ["ei:vision"], "IE18": ["ei:slow"], "IE19": ["ei:quiet"],
	"IE20": ["ei:cloak"], "IL06": ["ei:curse"], "IL07": ["ei:rick"], "IL08": ["ei:raise"], "IL09": ["ei:heal"],
	"IL10": ["ei:unnoticed"], "IL11": ["ei:sight"], "IL12": ["ei:amulet"],
}
const ABILITIES_EI := {"IC20": [["ei:bolt", "line"]], "IE08": [["ei:quarrel", "line"]]}
const TRIGGERS_EI := {"IE03": ["ei:bolt"], "IE14": ["ei:bolt"], "IE15": ["ei:flames"], "IC15": ["ei:shock"], "IL12": ["ei:toll"]}
const ARRIVALS_EI := {
	"IC03": "ei:curse", "IC08": "ei:acid", "IC13": "ei:arrow", "IC22": "ei:arrow", "IC23": "ei:bolt",
	"IC27": "ei:acid-breath", "IC29": "ei:rick", "IL04": "ei:acid-column",
}
const SUMMON := "ei:summon"
## What a figure lets go instead of striking. In EI these actors carry no
## weapon that hits: their blow is a spell of their own, and the Archer's a dart.
const BLOWS_EI := {
	"IC02": "ei:wisp-dart", "IC03": "ei:curse-bolt", "IC08": "ei:toad-spit", "IC09": "ei:dart", "IC13": "ei:harpy-fire",
	"IC15": "ei:bat-bolt", "IC20": "ei:banshee-bolt", "IC22": "ei:eye-fire", "IC23": "ei:horn-bolt", "IC24": "ei:shadow-acid",
	"IC25": "ei:mind-bolt", "IC27": "ei:dragon-acid", "IC29": "ei:spark",
}
## It touches with its horn as the lightning leaves it. The rest cast from
## where they stand.
const STABS := ["IC23"]
## The mesh of an arrow in EI's figures, its picture and the sound it lands with.
const MISSILE := ["efar1arrow", "arrow01"]
## EI's own weapon on EI's own three materials. Beasts have only their voice
## there, so they keep the host's bite.
const WEAPONS := {
	"IC01": "crash", "IC11": "crash", "IC17": "crash", "IC26": "crash", "IC07": "pierce", "IC28": "pierce", "IL01": "pierce",
	"IL02": "pierce", "IL03": "pierce", "IL05": "pierce", "IC12": "slash", "IL04": "slash", "IC18": "hands4", "IC21": "hands6",
}
const MATERIALS := {"Stone": "stone", "Bone": "stone", "Metal": "metal", "Mail": "metal"}
## What a figure's buff event shows: the Shaman's strength, a growing one.
const BUFF_EI := "ei:strength"
const DEATHS_EI := {"IC02": "ei:wisp-out", "IC19": "ei:thaw", "IC20": "ei:shatter", "IC24": "ei:shade-out"}
## The look EI keeps on a figure for as long as the spell lasts.
const LOOKS_BY_CARD := {
	"IE06": "haste", "IE10": "paralysed", "IE11": "feeble", "IE12": "antimagic", "IE13": "eagle", "IE14": "fence",
	"IE15": "firewall", "IE16": "regeneration", "IE18": "slow", "IE19": "quiet", "IL11": "sight",
}
const LOOKS := {
	"haste": {"parts": [[0x204b, 0.26, {"around": 0.85, "turn": 0.14}]], "hue": "red", "glow": 0.5},
	"slow": {"parts": [[0x204a, 0.26, {"around": 0.85, "turn": -0.03}]], "hue": "storm", "glow": 0.5},
	"paralysed": {"parts": [[0x204c, 1.0, {"frame": 4, "lift": -0.7, "thick": 1.2}]], "hue": "rose", "glow": 0.8},
	"feeble": {"parts": [[0x2049, 0.9]], "hue": "violet"},
	"antimagic": {"parts": [[0x201a, 0.8, {"rate": 2, "thick": 1.5}]], "hue": "gold", "glow": 0.8},
	"eagle": {"parts": [[0x2044, 1.0, {"thick": 1.2}]], "hue": "gold", "glow": 0.8},
	"sight": {"parts": [[0x2045, 1.0, {"thick": 1.4, "lift": -0.2}]], "hue": "storm", "glow": 0.8},
	"quiet": {"parts": [[0x204c, 1.0, {"lift": -0.7, "thick": 1.2}]], "hue": "acid", "glow": 0.8},
	"regeneration": {"parts": [[0x2048, 1.0]], "hue": "star"},
	"firewall": {"wall": 0.6, "away": 1.4, "half": 1.4, "most": 140, "hue": "fire", "glow": 5.0},
	"fence": {"fence": true, "away": 1.5, "half": 1.5, "lift": 0.9, "hue": "storm", "glow": 3.0},
}
## An invisible figure is still seen by the player who hid it.
const VEILED := 0.35
## Frames a dead creature takes to vanish, the last of its death clip.
const FADE_FRAMES := 12.0
## The light that gathers in the caster's hands, by EI's school of the spell.
const CHARGES := {
	"IS01": 0x2027, "IS04": 0x2027, "IE15": 0x2027, "IL07": 0x202a, "IS05": 0x2028, "IS12": 0x2028, "IE14": 0x2028,
	"IS03": 0x2029, "IS19": 0x2029, "IS02": 0x202b, "IS10": 0x202b, "IS09": 0x202b, "IS08": 0x202e, "IS18": 0x202e, "IL09": 0x202e,
	"IS11": 0x202a, "IE17": 0x202a, "IE13": 0x202a, "IL11": 0x202a, "IS13": 0x202c, "IS14": 0x202c, "IS16": 0x202c,
	"IL06": 0x202c, "IL08": 0x202c, "IL10": 0x202c, "IL12": 0x202c, "IE11": 0x202c,
}
const CHARGE := 0x202d   # enchantment
const CHARGE_HUES := {0x2027: "fire", 0x2028: "storm", 0x2029: "acid", 0x202a: "pale", 0x202b: "violet", 0x202c: "rose", 0x202d: "gold", 0x202e: "star"}
## Decibels that bring a sound to the level of the host's own of its kind.
## Measured on the loudest tenth of a second (host blows 0.24-0.31, its
## blessings 0.08-0.16). A voice plays 3 dB below full, so 3 is the most.
const LEVELS := {
	"firearrow/start": 1.5, "firearrow/end": 3.0, "firearrow/circle": 3.0, "acidray/start": 3.0, "acidray/end": 3.0,
	"acidray/circle": 3.0, "lightning/start": -4.0, "invokelight/start": 1.5, "fireball/end": -2.0, "poison/start": 0.0,
	"firework/2": 3.0, "firework/end": 3.0, "firewall/start": 1.0, "lightwall/circle": 2.0, "antimagic/start": 3.0,
	"lightsheild/start": 2.5, "poisonshield/start": -5.0, "regeneration/start": 3.0, "speed/start": 3.0,
	"silence/start": 2.5, "weaken/start": 2.0, "weaken/end": 3.0, "link/start": 3.0, "link/end": 3.0, "charm/start": 2.0,
	"feeblemind/start": 1.0, "invisibility/start": -3.0, "acidcolumn/start": -1.0, "shapechange/start": -1.0, "shrink/start": 1.5,
	"lichdom/end": -3.0, "tools/metal": -3.0, "enlarge/start": -1.0,
	"weapons/crash": 1.0, "weapons/slash": 1.0, "weapons/pierce": 3.0, "weapons/hands4": -5.0, "weapons/hands6": -6.0,
	"weapons/7": 0.0, "weapons/8": 0.0,
}

static var _live := {}
static var _bound := 0

# What the mounted archives can show ---------------------------------------

## Finds the EI effects this profile has every sheet for. A card with one
## missing keeps the host's effect, and a missing sound the host's sound.
static func bind(data: ELProfile) -> void:
	if not data is ELAllodsProfile or _bound == data.get_instance_id(): return
	_bound = data.get_instance_id()
	_live = {}
	var pack: Dictionary = (data as ELAllodsProfile).packs.get("EI", {})
	if not pack.has("textures"): return
	var bolts := noise(data).size() >= 51200
	for effect: String in FX:
		var there := true
		for file: String in files(FX[effect]):
			if file.is_empty() or not pack.textures.has(file + ".mmp"): there = false
		if FX[effect].do == "missile" and not pack.figures.has(MISSILE[0] + ".fig"): there = false
		if FX[effect].do in ["bolt", "sky", "storm"] and not bolts: there = false
		if there: _live[effect] = true
	if not pack.has("sfx"): return
	var sounds: Array[String] = []
	for effect: String in FX:
		for slot: String in ["cast", "fly", "land"]: sounds.append(FX[effect].get(slot, ""))
	for kind: String in ["crash", "slash", "pierce", "hands4", "hands6"]:
		for material: String in ["leather", "metal", "stone"]: sounds.append("weapons/%s/%s/1" % [kind, material])
	for sound: String in sounds:
		var path := sound_path(sound)
		var entry := path.trim_prefix("@allods/")
		if not sound.is_empty() and pack.sfx.has(entry): data._sounds[path] = [pack.sfx, entry]

## Sheets an effect draws from.
static func files(spec: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var kinds := []
	for slot: String in ["type", "star", "burst"]:
		if spec.has(slot): kinds.append(spec[slot])
	for part: Array in spec.get("parts", []): kinds.append(part[0])
	if spec.do == "missile": result.append(MISSILE[1])
	if spec.do == "stream": kinds.append(0x2014)
	if spec.has("spark"): kinds.append(0x2043)
	if spec.do in ["sky", "storm"]: kinds.append(0x2030)
	for kind: int in kinds: result.append(ELAllodsEmitter.SHEETS.get(kind, ""))
	if spec.do in ["bolt", "sky", "storm"]: result.append_array(["demonlightning", "demonlight"] if spec.get("red", false) else ["lightning", "smtglight"])
	return result

static func sound_path(sound: String) -> String:
	return "@allods/" + ("" if sound.get_slice("/", 0) in ["weapons", "tools"] else "magic/") + sound + ".wav"

## Decibels for a sound of FX, or for a weapon on any material.
static func level(sound: String) -> float:
	if LEVELS.has(sound): return LEVELS[sound]
	return LEVELS.get(sound.get_slice("/", 0) + "/" + sound.get_slice("/", 1), 0.0)

## What a weapon of `kind` sounds like on this figure.
static func weapon_sound(kind: String, target: Node) -> String:
	var skin := String(target.get_meta("skin_sound", "")).strip_edges() if target != null else ""
	return "weapons/%s/%s/1" % [kind, MATERIALS.get(skin, "leather")]

## The sound of an EI figure's own weapon on its target, or nothing.
static func hit_sound(data: ELProfile, attacker: Node, target: Node) -> String:
	if not data is ELAllodsProfile or not attacker is ELModel: return ""
	bind(data)
	var kind: String = WEAPONS.get(data.models.get((attacker as ELModel).template.to_lower(), ""), "")
	if kind.is_empty(): return ""
	var sound := weapon_sound(kind, target)
	return sound if has_sound(data, sound) else ""

static func has_sound(data: ELAllodsProfile, sound: String) -> bool:
	return data._sounds.has(sound_path(sound))

static func sheet(data: ELAllodsProfile, file: String) -> Texture2D:
	var known: Dictionary = data.get_meta("ei_sheets", {})
	if not known.has(file): store_sheet(data, file, decode_sheet(sheet_bytes(data, file)))
	return data.get_meta("ei_sheets", {}).get(file)

static func sheet_bytes(data: ELAllodsProfile, file: String) -> PackedByteArray:
	return data.packs.EI.textures.read(file + ".mmp") if data.packs.EI.textures.has(file + ".mmp") else PackedByteArray()

static func decode_sheet(bytes: PackedByteArray) -> Image:
	var image := ELAllodsModels.picture(bytes) if not bytes.is_empty() else null
	if image != null and not image.is_empty() and not image.has_mipmaps() and not image.is_compressed(): image.generate_mipmaps()
	return image

static func store_sheet(data: ELAllodsProfile, file: String, image: Image) -> void:
	var known: Dictionary = data.get_meta("ei_sheets", {})
	if not known.has(file): known[file] = ImageTexture.create_from_image(image) if image != null and not image.is_empty() else null
	data.set_meta("ei_sheets", known)

## What a battle's warm-up readies for an effect (ELBattleWarmup): the sheets
## not loaded yet, its sounds, and a material of each kind the effects draw with.
static func sheets_to_load(data: ELAllodsProfile, effect: String) -> Array[String]:
	return files(FX[effect]).filter(func(file: String) -> bool: return not data.get_meta("ei_sheets", {}).has(file))

static func sounds_of(data: ELAllodsProfile, effect: String) -> Array[String]:
	var result: Array[String] = []
	for slot: String in ["cast", "fly", "land"]:
		var sound: String = FX[effect].get(slot, "")
		if not sound.is_empty() and has_sound(data, sound): result.append(sound_path(sound))
	return result

static func warm_materials(fx: ELCombatEffects, effects: Array[String], cards: Array[String]) -> Array[Material]:
	var result: Array[Material] = []
	var on := stage(fx) if not effects.is_empty() else null
	if on == null: return result
	var seen := {}
	for effect in effects:
		for part: Array in FX[effect].get("parts", []):
			var material := on._material(part[0])
			if material == null or seen.has(material.shader): continue
			seen[material.shader] = true
			result.append(material)
	if cards.has("IC02"):
		var star := wisp_star(fx.profile)
		if star != null: result.append(star.material)
	return result

## The noise of the lightning, 32 tables of 400 floats.
static func noise(data: ELAllodsProfile) -> PackedByteArray:
	if not data.has_meta("ei_noise"):
		var path: String = data.packs.EI.root.path_join("gfx.res")
		var bytes := PackedByteArray()
		if FileAccess.file_exists(path):
			var archive := ELArchive.open(path)
			if archive.error.is_empty() and archive.has("lightning.dat"): bytes = archive.read("lightning.dat")
		data.set_meta("ei_noise", bytes)
	return data.get_meta("ei_noise")

static func is_ei(effect: String) -> bool:
	return effect.begins_with("ei:")

static func live(effects: Array) -> bool:
	return not effects.is_empty() and effects.all(func(effect: String) -> bool: return _live.has(effect))

## Adds the EI effects to the host's effect list, for its hit timing.
static func extend(data: ELProfile, known: Dictionary) -> Dictionary:
	if not data is ELAllodsProfile: return known
	bind(data)
	for effect: String in FX:
		if known.has(effect) or not _live.has(effect): continue
		var hit := int(FX[effect].hit)
		var arrives := effect == SUMMON
		known[effect] = {"name": effect, "particles": [], "objects": [], "lights": [], "faders": [], "scene_lights": [], "points": {},
			"frames": frames(effect), "tracks": {}, "events": [], "hit_events": [hit] if hit > 0 and not arrives else [], "summon_events": [hit] if arrives else []}
	return known

## Length of an effect in frames, where something waits for its end.
static func frames(effect: String) -> int:
	return int(FX.get(effect, {}).get("frames", 0))

## The summon effect of an Allods card, whoever plays it. "" when the mounted
## files lack a part of it: the host's own one stands in.
static func summon(color: String) -> String:
	return SUMMON if color == ELAllodsProfile.COLOR and _live.has(SUMMON) else ""

## The host's effect whose sound fills in for a missing one of `effect`.
static func stock(data: ELProfile, effect: String) -> String:
	return ELCombatEffects.Table.summon_effect(data.id, "") if effect == SUMMON else String(FX[effect].get("stock", ""))

## How much higher a figure flies than the host's own flyers, which hover up to
## a metre over the ground. The host's blessings and curses start at the feet
## and reach that far. The Foxbat flies over them.
const HOST_HOVER := 1.0
static func hover(figure: Node3D) -> float:
	if not figure is ELModel or not (figure as ELModel)._animations is ELAllodsModels: return 0.0
	var rig: ELAllodsModels = (figure as ELModel)._animations
	return maxf(0.0, float(rig.home.get("low", 0.0)) * figure.scale.y - HOST_HOVER) if rig.flyer else 0.0

# What a card shows ---------------------------------------------------------

static func base(card: String) -> String:
	return ELAllodsRunes.base(card)

static func cast(card: String) -> Array:
	var own: Array = CAST_EI.get(base(card), [])
	return own if live(own) else CAST.get(base(card), [])

static func trigger(card: String) -> Array:
	var own: Array = TRIGGERS_EI.get(base(card), [])
	return own if live(own) else TRIGGERS.get(base(card), [])

static func ability(card: String) -> Array:
	var own: Array = ABILITIES_EI.get(card, [])
	return own if not own.is_empty() and live([own[0][0]]) else ABILITIES.get(card, [])

static func arrival(card: String) -> String:
	var own: String = ARRIVALS_EI.get(card, "")
	return own if _live.has(own) else ARRIVALS.get(card, "")

## Whether what a creature does as it arrives waits until it stands there.
static func shoots(card: String) -> bool:
	return is_ei(arrival(card))

static func buff(card: String) -> String:
	return BUFF_EI if _live.has(BUFF_EI) and card.begins_with("I") else ""

## Whether an arriving creature's cue waits until it stands there, instead of
## starting with its summon effect.
static func waits(cue: Dictionary) -> bool:
	if cue.kind == "island_arrival": return shoots(cue.card)
	return cue.kind == "island_buff" and int(cue.get("arrival", -1)) >= 0 and not buff(cue.card).is_empty()

## The node that draws EI effects for a battle. Made with the first of them.
static func stage(fx: ELCombatEffects) -> ELAllodsParticles:
	if fx._islands == null and fx.profile is ELAllodsProfile and fx.is_inside_tree():
		fx._islands = ELAllodsParticles.new()
		fx._islands.setup(fx, fx.profile)
		fx.add_child(fx._islands)
	return fx._islands

## Whether a figure steps into its blow: one that casts stands and lets go.
static func steps_in(code: String) -> bool:
	return code in STABS or not _live.has(BLOWS_EI.get(code, ""))

## The arrow of the mounted figures, flying along +Z.
static func missile(data: ELAllodsProfile) -> Array:
	if not data.has_meta("ei_missile"):
		var made := []
		var fig := ELAllodsModels.figure(data.packs.EI.figures.read(MISSILE[0] + ".fig"), Vector3.ZERO)
		var picture := sheet(data, MISSILE[1])
		if not fig.is_empty() and picture != null:
			var material := ELFigure.material(picture)
			material.alpha_scissor_threshold = 0.3
			made = [ELFigure.mesh(fig), material]
		data.set_meta("ei_missile", made)
	return data.get_meta("ei_missile")

## A figure's own blow in the melee, let go on its hit frame. Returns the
## seconds until it lands, 0 for a figure that strikes with its weapon.
static func blow(fx: ELCombatEffects, model: ELModel, target: Node3D) -> float:
	if not is_instance_valid(fx) or not fx.profile is ELAllodsProfile: return 0.0
	var effect: String = BLOWS_EI.get(fx.profile.models.get(model.template.to_lower(), ""), "")
	if not _live.has(effect) or fx.play(effect, {"Start": [model], "Finish": [target]}) == 0: return 0.0
	return ELCombatEffects.effect_hit_delay(fx.profile, effect)

## ELCombatEffects.play for a name of FX.
static func start(fx: ELCombatEffects, effect: String, bindings: Dictionary) -> int:
	if not _live.has(effect): return 0
	var on := stage(fx)
	return on.launch(effect, FX[effect], bindings, fx.enabled) if on != null else 0

## The spell gathers in its caster's hands until the gesture lets it go.
static func charge(fx: ELCombatEffects, caster: ELModel, card: String, seconds: float) -> void:
	var own := cast(card)
	if seconds < 0.15 or caster == null or own.is_empty() or not is_ei(own[0]) or not fx.enabled: return
	var on := stage(fx)
	if on != null: on.charge(CHARGES.get(base(card), CHARGE), caster, seconds)

## Each site comes from the resolved rules. Splash, filtered spells and
## extra targets never re-roll or require selecting a second figure.
static func play(fx: Node, models: Dictionary, pending: Dictionary) -> void:
	var card := base(pending.card)
	var side := int(pending.side)
	var target := int(pending.target)
	var ids: Array = pending.get("island_sites", [])
	var source := side
	var cues := cast(card)
	var own := not cues.is_empty() and is_ei(cues[0])
	match card:
		"IS13":
			source = target
			ids = [1 - side]
		"IL08":
			ids = pending.affected.filter(func(i: int): return i >= 2)
		"IS20": ids = [0, 1]
		"IE11": ids = [1 - side]
		"IE17": if own: ids = [1 - side]
		"IE14", "IE15": ids = [side]
		"IS04":
			var struck: Array = pending.get("island_full", [target])
			_bind(fx, models, "ei:splash" if own else "RedDamage", side, ids.filter(func(id: int) -> bool: return not struck.has(id)))
			ids = struck
		_:
			if ids.is_empty(): ids = [target if target >= 2 else side]
	for cue: String in cues:
		_bind(fx, models, cue, source, [side] if cue in ["GainLife", "Draw", "ei:heal"] else ids)

static func _bind(fx: Node, models: Dictionary, cue: String, source: int, ids: Array) -> void:
	var sites := []
	for id: int in ids:
		if models.has(id): sites.append(models[id])
	if sites.is_empty(): return
	if is_ei(cue):
		var from := [models[source]] if models.has(source) else []
		fx.play(cue, {"Start": from, "Finish": sites})
	elif cue in ["RedFireStream", "BlackRedirect", "RedZap", "Fireball"]:
		if models.has(source):
			for site: Node in sites:
				fx.play(cue, {"Start": [models[source]], "Finish": [site]})
	elif cue == "FireballExpl":
		fx.play(cue, {"Finish": sites})
	else:
		fx.play(cue, {"Target": sites})

## A newly built creature: the Wisp's own stars, and what it leaves dying.
static func attach(fx: ELCombatEffects, model: ELModel, card: String, source: ELAllodsProfile) -> void:
	model.soft_turn = true
	if card == "IC02": attach_wisp(model, source)
	if not DEATHS_EI.has(card): return
	model.animation_started.connect(func(clip: String) -> void:
		if clip != "udeath" or not is_instance_valid(fx) or model.has_meta("ei_gone"): return
		model.set_meta("ei_gone", true)
		fx.play(DEATHS_EI[card], {"Target": [model]}))

## Keeps the lasting looks on the figures as the screen shows them. `view` is
## the duel's ELDuelView. A spell of one turn is only in the rules, so it is
## read once nothing waits to be shown.
static func dress(fx: ELCombatEffects, view: Node, delta: float) -> void:
	if not is_instance_valid(fx) or not fx.profile is ELAllodsProfile or not is_instance_valid(view.duel): return
	var on := stage(fx)
	if on == null: return
	on.dress_in -= delta
	if on.dress_in <= 0.0:
		on.dress_in = 0.12
		var settled: bool = not view._presentation_held() and not view._cast_busy() and view._effect_cast.is_empty() and view._arrivals.is_empty()
		var wanted := {}
		if fx.enabled:
			for id: int in view.models:
				var model: ELModel = view.models[id]
				if not is_instance_valid(model) or not model.visible or model.get_meta("dying", false): continue
				var record: Dictionary = view.shown_hero(id) if id < 2 else view.shown_creature(id)
				for look: String in looks_of(record): wanted["%d|%s" % [id, look]] = {"name": look, "model": model}
				if id < 2 or not settled: continue
				var brief := brief_flags(view.duel.creatures.get(id, {}))
				model.set_meta("ei_hasty", "Restless" in brief)
				model.set_meta("ei_unseen", "Elusive" in brief)
			for id: int in view.models:
				var model: ELModel = view.models[id]
				if id >= 2 and is_instance_valid(model) and model.visible and model.get_meta("ei_hasty", false) and not model.get_meta("dying", false):
					wanted["%d|haste" % id] = {"name": "haste", "model": model}
		on.sync(wanted)
	for id: int in view.models:
		var model: ELModel = view.models[id]
		if id < 2 or not is_instance_valid(model): continue
		if model.get_meta("dying", false) and model.clip == "udeath":
			# The host takes the body away with the clip's last frame. Let it
			# thin out over the frames before, from what it showed of itself.
			var left := (model.clip_frames() - 1 - model.frame) / FADE_FRAMES
			if left < 1.0 and not model.get_meta("pale", false):
				model.set_opacity(maxf(left, 0.0) * (VEILED if model.get_meta("ei_unseen", false) and fx.enabled else 1.0))
		else: on.veil(model, fx.enabled and model.get_meta("ei_unseen", false), delta)

static func looks_of(record: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for worn: Variant in record.get("enchantments", []):
		if not worn is Dictionary: continue
		var look: String = LOOKS_BY_CARD.get(base(String(worn.get("card", ""))), "")
		if not look.is_empty() and not result.has(look) and _drawable(look): result.append(look)
	return result

static func _drawable(look: String) -> bool:
	var spec: Dictionary = LOOKS[look]
	if spec.has("fence"): return _live.has("ei:bolt")
	if spec.has("wall"): return _live.has("ei:flames")
	return _live.has("ei:strength") and _live.has("ei:haste") and _live.has("ei:feeble") and _live.has("ei:antimagic")

static func brief_flags(creature: Dictionary) -> Array:
	var result := []
	for effect: Variant in creature.get("temporary", []):
		if effect is Dictionary and effect.get("kind") == "island": result.append_array(effect.get("flags", []))
	return result

## EI's 0x204d emitter belongs to a living Wisp. The five crystals have a
## full-size orbit but each one is only a few pixels wide at duel distance.
## Frame 3 in the bottom row of stun.mmp is the green star.
static func wisp_star(source: ELAllodsProfile) -> QuadMesh:
	if not source.has_meta("wisp_stars"):
		var sheet: PackedByteArray = source.packs.EI.textures.read("stun.mmp")
		if sheet.is_empty(): return null
		var atlas := ELAllodsModels.picture(sheet)
		if not atlas: return null
		var size := atlas.get_size() / 4
		if size.x < 1 or size.y < 1: return null
		var star := atlas.get_region(Rect2i(size * 3, size))
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = ImageTexture.create_from_image(star)
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.22
		quad.material = material
		source.set_meta("wisp_stars", quad)
	return source.get_meta("wisp_stars")

static func attach_wisp(model: ELModel, source: ELAllodsProfile) -> void:
	if not model.parts.has("soul"): return
	# Hits on empty space between the stones should still select this actor.
	model.set_meta("pick_radius", 0.6)
	var star := wisp_star(source)
	if star == null: return
	var stars := CPUParticles3D.new()
	stars.name = "WispStars"
	stars.mesh = star
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.amount = 20
	stars.lifetime = 1.1
	stars.preprocess = 0.9
	stars.local_coords = false
	stars.gravity = Vector3.ZERO
	stars.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	stars.emission_sphere_radius = 0.65
	stars.scale_amount_min = 0.65
	stars.scale_amount_max = 1.35
	stars.color_ramp = Gradient.new()
	stars.color_ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 1.0])
	stars.color_ramp.colors = PackedColorArray([Color(1,1,1,0), Color.WHITE, Color.WHITE, Color(1,1,1,0)])
	model.parts.soul.add_child(stars)
	model.animation_started.connect(func(clip: String):
		stars.emitting = clip != "udeath"
	)
