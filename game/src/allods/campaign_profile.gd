class_name ELAllodsCampaignProfile
extends ELAllodsProfile
## The second game with Evil Islands and the story campaign "The Unlocked
## Door" on top. Chapters, saves and battles of that campaign use this profile
## in place of the host's; the host's own tables, texts and files stay as they
## are. Everything original comes from the installed games, everything written
## for the campaign from `folder`:
##
## campaign.json
##   {"name": KEY, "description": KEY,   campaign title and the Info text
##    "chapters": [{
##      "id": "al1_uninvited",           maps/<id>.json and maps/<id>.scp
##      "version": 1,                    raise it when a released map changes:
##                                       saves name their map, and an old save
##                                       cannot continue on another layout
##      "header": KEY, "briefing": KEY,  caption and text of the campaign map's
##                                       Briefing page (voiced under the key)
##      "journey": [[x, y], ...],        red dots on the world map, in its
##                                       pixels; the hero stands on the last
##      "island": {...},                 its place on Gipath instead: see
##                                       ELAllodsIslandMap
##      "music": {...},                  its tracks: see allods/music.gd
##      "interlude": true}],             no victory picture (story scenes)
##    "prices": {"IC01": [herbs, gems, flames]}}   optional; PRICES otherwise
## strings.json  {KEY: {"en": text, "ru": text}}
## lines.json    [{"key": KEY, "speaker": NAME, "journal": 0|1, "en": text,
##                "ru": text, ...}], the spoken lines. MV_AL<n>_S<ss>_P<pp> is
##                a line of scene ss in chapter al<n>_...: see _scenes
## maps/common.scp   shared functions, read before every chapter's own script
## voices/<en|ru>/<KEY>.voice   MP3 data. The name keeps the editor from
##                              importing it, which would leave the bytes out
##                              of an exported build.
##
## A chapter's map is made by ELAllodsCampaignMap from its layout and mounted
## as Maps/allods_<id>_v<version>. Shapes rows a map may name: "Allods-<code>"
## for every leader (D00, D02 ...) and creature (IC01 ...).
const CAMPAIGN := "Allods"
const TITLE := {"en": "The Unlocked Door", "ru": "Незапертая дверь"}
const AUTOSAVE := "user://allods-campaign-autosave.json"
## Generated maps, read back by the ordinary map loader.
const BUILT := "user://allods-campaign"
const MAP_PREFIX := "allods_"
const LAYOUTS := "res://src/allods/campaign_map.gd"
const CREATURE_FACE := 8500
## The original figures stand about this much over their model size.
const ADVENTURE_SCALE := 1.25
## Herbs, gems and flames by rarity, plus herbs for each point of ether, near
## the averages of the original shops.
const PRICES := {"Cantrip": [0, 0, 0, 0], "Common": [8, 0, 0, 2], "Rare": [17, 5, 0, 1], "Unique": [20, 9, 6, 1]}
## A rune is bought for good, for about what a cheap card costs.
const RUNE_PRICES := {"IREF": [9, 0, 0, 0], "IRTG": [9, 0, 0, 0], "IRAR": [10, 2, 1, 0], "IRDU": [6, 0, 0, 0], "IRFI": [6, 0, 0, 0], "IREN": [8, 0, 0, 0], "IRRA": [10, 1, 2, 0]}
const MISSING := {
	"en": "This campaign needs Etherlords II and Evil Islands. In the main menu open Evil Islands at the top left, switch it on and choose its folder or installer. Then load the game again.",
	"ru": "Для этой кампании нужны «Демиурги II» и «Проклятые Земли». В главном меню слева вверху откройте «Проклятые Земли», включите их и укажите папку или установщик. Затем загрузите игру снова.",
}
const MISSING_ADD_ON := {
	"en": "This saved game uses spells of Lost in Astral. In the main menu open Evil Islands at the top left, switch Lost in Astral on and choose its folder or discs. Then load the game again.",
	"ru": "В этом сохранении есть заклинания «Затерянных в Астрале». В главном меню слева вверху откройте «Проклятые Земли», включите «Затерянных в Астрале» и укажите папку игры или диски. Затем загрузите игру снова.",
}

## Where the campaign's own files are; a test may point both elsewhere.
static var folder := "res://campaigns/allods"
static var layouts := LAYOUTS
static var _shared: ELAllodsCampaignProfile
static var _stamp: Array = []
static var _plan := {}
static var _plan_folder := ""
## Why the last request for the overlay failed.
static var problem := ""

var _creature_faces: Array[String] = []
var _voice_keys := {}
var _lines: Array = []
var _built := {}
var _hours := {}
var _object_names := {}

# --- Finding the overlay ----------------------------------------------------

## Whether the campaign can be offered: cheap enough for a menu.
static func installed(host: ELProfile) -> bool:
	return host != null and host.id == "el2" and not plan().is_empty() and FileAccess.file_exists(folder.path_join("maps/common.scp")) and active(host)

## Portraits and generated maps are kept with the overlay, so one is shared
## until the games, their folders or the language change.
static func of(host: ELProfile) -> ELAllodsCampaignProfile:
	problem = ""
	if host is ELAllodsCampaignProfile: return host
	if not installed(host):
		problem = say(MISSING, host)
		return null
	var roots := paths(host)
	var extra := bool(settings().get("enabled", true))
	var stamp := [host.generation, roots, extra, ELRemakeText.language(host), folder, layouts]
	if _shared != null and _stamp == stamp: return _shared
	var next := ELAllodsCampaignProfile.new()
	if not next.open(host, roots, extra) or not next._add_campaign(host):
		problem = next.error
		return null
	_shared = next
	_stamp = stamp
	return next

## Whether a chapter row, a progress or a save's scenario is this campaign's.
static func plays(scenario: Variant) -> bool:
	if not scenario is Dictionary: return false
	var progress: Variant = scenario.get(ELSecondCampaign.KEY, scenario)
	return progress is Dictionary and str(progress.get("current", scenario.get("campaign", ""))) == CAMPAIGN

## The mounted games as a chapter, save or battle of `scenario` sees them:
## the overlay stands in for the second game only in its own campaign.
static func profiles_for(profiles: Dictionary, scenario: Variant) -> Dictionary:
	if not plays(scenario) or not profiles.has("el2"): return profiles
	var overlay := of(profiles.el2)
	return profiles.merged({"el2": overlay}, true) if overlay != null else profiles

## The message for a save or progress this installation cannot open, "" when
## it can. `heroes` are the saved hero records.
static func refusal(profiles: Dictionary, scenario: Variant, heroes: Array = []) -> String:
	if not plays(scenario): return ""
	if not profiles.has("el2"): return say(MISSING, null)
	var overlay := of(profiles.el2)
	if overlay == null: return problem
	if overlay.lia: return ""
	for hero: Variant in heroes:
		if not hero is Dictionary: continue
		# Its travellers already stand on the map.
		if hero.get("visible", false) and hero.get("alive", true) and str(hero.get("shape", "")) in ELAllodsCampaignScenery.ADD_ON: return say(MISSING_ADD_ON, profiles.el2)
		for list: String in ["cards", "spell_stock", "formulas"]:
			var entries: Variant = hero.get(list, [])
			if entries is Dictionary: entries = entries.keys()
			if not entries is Array: continue
			for code: Variant in entries:
				if code is String and Data.CARDS.has(Runes.base(Runes.modern(code))) and not overlay.definitions.has(Runes.base(Runes.modern(code))): return say(MISSING_ADD_ON, profiles.el2)
	return ""

## Every hero block a between-chapter progress carries.
static func carried_heroes(progress: Dictionary) -> Array:
	var block: Variant = progress.get("intermission", {})
	if not block is Dictionary: return []
	var party: Variant = block.get("party", {})
	return party.values().map(func(kept: Variant) -> Variant: return kept.get("hero", {}) if kept is Dictionary else {}) if party is Dictionary else []

static func say(entry: Dictionary, host: ELProfile) -> String:
	return str(entry.ru if host != null and ELRemakeText.language(host) == "ru" else entry.en)

# --- The campaign's own files -----------------------------------------------

## campaign.json, {} when it is missing or unreadable.
static func plan() -> Dictionary:
	if _plan_folder != folder:
		_plan_folder = folder
		var read_plan: Variant = _json(folder.path_join("campaign.json"))
		_plan = read_plan if read_plan is Dictionary and read_plan.get("chapters") is Array and not read_plan.chapters.is_empty() else {}
	return _plan

static func chapters() -> Array:
	return plan().get("chapters", [])

static func map_id(chapter: Dictionary) -> String:
	return "%s%s_v%d" % [MAP_PREFIX, chapter.id, int(chapter.get("version", 1))]

## The chapter a mounted map belongs to, or {}.
static func chapter_of(id_of_map: String) -> Dictionary:
	for chapter: Dictionary in chapters():
		if map_id(chapter) == id_of_map: return chapter
	return {}

static func is_interlude(row: int) -> bool:
	return row >= 0 and row < chapters().size() and bool(chapters()[row].get("interlude", false))

static func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null

## Fills `campaign` as a .cpg document does the shipped ones.
func describe(campaign: ELCampaign) -> bool:
	campaign.title = text(str(plan().get("name", "")))
	campaign.description_key = str(plan().get("description", ""))
	campaign.description = text(campaign.description_key)
	for chapter: Dictionary in chapters():
		var mounted := map_id(chapter)
		var journey: Array = chapter.get("journey", [])
		var at: Array = journey[-1] if not journey.is_empty() else [0, 0]
		campaign.scenarios.append({"file_name": mounted, "script": "maps\\" + mounted, "map": "GlobalMap", "movie": "", "map_x": str(at[0]), "map_y": str(at[1]),
			"header": str(chapter.get("header", "")), "briefing": str(chapter.get("briefing", ""))})
	return true

## The hour a map stands at (a phase of ELDayNight), -1 when time passes.
func fixed_phase(id_of_map: String) -> float:
	if not _hours.has(id_of_map):
		var chapter := chapter_of(ELArchive.key(id_of_map).get_file())
		_hours[id_of_map] = ELAllodsCampaignMap.fixed_phase(str(chapter.id)) if not chapter.is_empty() else -1.0
	return _hours[id_of_map]

## Title and one line for a map object's tooltip. strings.json names a single
## object AL_O_<chapter>_<its name in the layout>, as AL_O_AL3_SHOP, and a kind
## of building by its title `key`; "<key>_TIP" is the line. {} without a line.
func object_words(id_of_map: String, uid: int, key := "") -> Dictionary:
	if not _object_names.has(id_of_map):
		var chapter := chapter_of(ELArchive.key(id_of_map).get_file())
		var layout: Variant = _json(folder.path_join("maps/%s.json" % chapter.id)) if not chapter.is_empty() else null
		var names := ELAllodsCampaignMap.names_of(layout) if layout is Dictionary else {}
		var own := {}
		for name: String in names:
			var title := "AL_O_%s_%s" % [str(chapter.id).get_slice("_", 0).to_upper(), name]
			if texts.has(title): own[int(names[name])] = title
		_object_names[id_of_map] = own
	key = _object_names[id_of_map].get(uid, key)
	return {"title": text(key), "body": text(key + "_TIP")} if texts.has(key + "_TIP") else {}

func chapter_title(id_of_map: String) -> String:
	return text(str(chapter_of(id_of_map).get("header", id_of_map)))

func _add_campaign(host: ELProfile) -> bool:
	var language := "ru" if russian else "en"
	var other := "en" if russian else "ru"
	var strings: Variant = _json(folder.path_join("strings.json"))
	if strings is Dictionary:
		for key: String in strings:
			texts[key] = str(strings[key].get(language, strings[key].get(other, key)))
			_voice_keys[key.to_lower()] = key
	var lines: Variant = _json(folder.path_join("lines.json"))
	if lines is Array:
		_lines = lines
		for line: Dictionary in lines:
			texts[str(line.key)] = str(line.get(language, line.get(other, line.key)))
			_voice_keys[str(line.key).to_lower()] = str(line.key)
	_add_shapes(host)
	_add_prices()
	_add_specializations(host)
	return true

## Figures a released map names -> the ones shown for them. Lambda-100C stands on
## her maps as BlackMale-3 but is a woman. A map cannot change once it is
## released (saves hold its checksum), and so she is put right in saves as well.
const RECAST := {"BlackMale-3": "BlackFemale-4"}

func _add_shapes(host: ELProfile) -> void:
	tables.Shapes = host.table("Shapes").duplicate()
	for shape: String in RECAST:
		if tables.Shapes.has(RECAST[shape]): tables.Shapes[shape] = tables.Shapes[RECAST[shape]]
	for leader: String in leaders:
		var row: Dictionary = tables.HeroTemplates[leader].duplicate()
		row.HeroTemplate = leader
		_shape(leader, row, str(row.get("Texture2", "")))
		# The looks a hero grows into (ELHeroLooks), each with its own portrait.
		for outfit: String in Looks.ACTORS:
			if not outfit.begins_with(leader + "-"): continue
			var later := row.duplicate()
			var skin := "island_" + outfit.to_lower()
			later.merge({"Model": skin, "Texture": skin, "Texture2": skin + "-kit", "Face": CREATURE_FACE + _creature_faces.size()}, true)
			if ".st." in str(Looks.ACTORS[outfit].layers) or ".mt." in str(Looks.ACTORS[outfit].layers): later.SkinSndType = "Metal"
			_creature_faces.append(outfit)
			_shape(outfit, later, later.Texture2)
	# People without a name (Looks) sound like a hero of their sex.
	for person: String in Looks.ACTORS:
		if not person.begins_with("V"): continue
		var leader := "D04" if Looks.ACTORS[person].model == "unhufe" else "D08"
		var row: Dictionary = tables.HeroTemplates[leader].duplicate()
		var skin := "island_" + person.to_lower()
		row.merge({"HeroTemplate": leader, "Model": skin, "Texture": skin, "Face": CREATURE_FACE + _creature_faces.size()}, true)
		row.erase("Texture2")
		if Looks.ACTORS[person].has("second"): row.Texture2 = skin + "-kit"
		_creature_faces.append(person)
		_shape(person, row, str(row.get("Texture2", "")))
	for code: String in Data.CARDS:
		if not tables.CombatCreatures.has(code): continue
		var row: Dictionary = tables.CombatCreatures[code].duplicate()
		row.merge({"Color": COLOR, "SpellCode": code, "FigureScale": row.Scale, "Face": CREATURE_FACE + _creature_faces.size()}, true)
		_creature_faces.append(code)
		_shape(code, row, str(row.get("SecTexture", "")))
		# A map may give a creature's card as its title.
		texts.get_or_add(code, texts.get(code + "Nm", code))

func _shape(code: String, row: Dictionary, second: String) -> void:
	row.merge({"AdvMod": row.Model, "AdvTex1": row.Texture, "AdvScale": ADVENTURE_SCALE, "SndAdvDir": row.SndDir}, true)
	if not second.is_empty(): row.AdvTex2 = second
	tables.Shapes[shape_of(code)] = row

static func shape_of(code: String) -> String:
	return COLOR + "-" + hero_id(code)

func _add_prices() -> void:
	var own: Dictionary = plan().get("prices", {})
	for code: String in definitions.keys() + RUNE_PRICES.keys():
		var row: Dictionary = tables.CombatSpells[code]
		var usual: Array = RUNE_PRICES[code] if RUNE_PRICES.has(code) else PRICES[row.Rarity]
		var price: Array = own.get(code, [int(usual[0]) + int(usual[3]) * int(row.OriginalCost), usual[1], usual[2]])
		row.CostRoot = int(price[0])
		row.CostRuby = int(price[1])
		row.CostStone = int(price[2])

## Island heroes may learn what at least two of the four races share; the
## others speak of one race's own spells and creatures.
func _add_specializations(host: ELProfile) -> void:
	tables.HeroesSpecs = host.table("HeroesSpecs").duplicate()
	for code: String in tables.HeroesSpecs:
		var colors: Variant = tables.HeroesSpecs[code].get("MagicColor")
		if not colors is Array or colors.count("White") + 2 > colors.size(): continue
		var row: Dictionary = tables.HeroesSpecs[code].duplicate()
		row.MagicColor = colors + [COLOR]
		tables.HeroesSpecs[code] = row

# --- Chapters as mounted files ----------------------------------------------

func file(relative: String) -> String:
	var key := ELArchive.key(relative)
	if key.begins_with("maps/" + MAP_PREFIX):
		var chapter := chapter_of(key.get_file().get_basename())
		if not chapter.is_empty(): return _mounted(chapter, key.get_extension())
	return super.file(relative)

func script_bytes(name: String) -> PackedByteArray:
	var chapter := chapter_of(ELArchive.key(name).get_file().get_basename())
	if chapter.is_empty(): return super.script_bytes(name)
	var made := _made(chapter)
	if made.is_empty(): return PackedByteArray()
	var parts: Array[String] = [str(made.get("script_header", "")), _scenes(chapter)]
	for name_of: String in ["common", chapter.id]:
		var path := folder.path_join("maps/%s.scp" % name_of)
		if FileAccess.file_exists(path): parts.append(FileAccess.get_file_as_string(path).replace("\r\n", "\n"))
	return "\n".join(parts).to_utf8_buffer()

## The chapter's spoken scenes as script functions, one line after another:
##   function Play_S02( a, b )
##     if InScene( 1, a, b ) then Say( HUNTER, "MV_AL1_S02_P01", 0 ); end;
##   end;
## The scripts define InScene (whether line n belongs to this call), Say and
## the speakers. No tables: globals go into the save.
func _scenes(chapter: Dictionary) -> String:
	var pattern := RegEx.create_from_string("^MV_AL(\\d+)_S(\\d+)_P(\\d+)$")
	var number := RegEx.create_from_string("^al(\\d+)_").search(str(chapter.id))
	if number == null: return ""
	var scenes := {}
	for line: Dictionary in _lines:
		var parts := pattern.search(str(line.key))
		if parts == null or int(parts.get_string(1)) != int(number.get_string(1)) or not str(line.get("speaker", "")).is_valid_identifier(): continue
		scenes.get_or_add(parts.get_string(2), []).append([int(parts.get_string(3)), "  if InScene( %d, a, b ) then Say( %s, \"%s\", %d ); end;" % [int(parts.get_string(3)), line.speaker, line.key, int(line.get("journal", 0))]])
	var result: Array[String] = []
	for scene: String in scenes:
		scenes[scene].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		result.append("function Play_S%s( a, b )\n%s\nend;" % [scene, "\n".join(scenes[scene].map(func(line: Array) -> String: return line[1]))])
	return "\n".join(result)

## The campaign list only asks whether a chapter exists; its map is generated
## when a loader first reads it.
func _mounted(chapter: Dictionary, extension: String) -> String:
	if not extension in ["map", "bm1"]: return ""
	var path := BUILT.path_join(map_id(chapter) + "." + extension)
	return path if not _made(chapter).is_empty() else ""

func _made(chapter: Dictionary) -> Dictionary:
	if _built.has(chapter.id): return _built[chapter.id]
	var layout: Variant = _json(folder.path_join("maps/%s.json" % chapter.id))
	if not layout is Dictionary: return _broken(chapter, "its layout is missing")
	var made: Dictionary = load(layouts).build(layout, self)
	if str(made.get("map", "")).is_empty(): return _broken(chapter, str(made.get("error", "its map could not be made")))
	DirAccess.make_dir_recursive_absolute(BUILT)
	var path := BUILT.path_join(map_id(chapter))
	if not _store(path + ".map", str(made.map).to_utf8_buffer()) or not _store(path + ".bm1", made.get("minimap", PackedByteArray())): return _broken(chapter, "its map could not be written")
	_built[chapter.id] = {"script_header": made.get("script_header", "")}
	return _built[chapter.id]

func _broken(chapter: Dictionary, reason: String) -> Dictionary:
	error = "Chapter %s: %s." % [chapter.id, reason]
	push_error(error)
	return {}

## Another running game may be reading the same map: equal bytes stay.
static func _store(path: String, bytes: PackedByteArray) -> bool:
	if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == bytes: return true
	return ELSafeFile.write_bytes(path, bytes)

# --- Reads --------------------------------------------------------------------

func read(archive: String, path: String) -> PackedByteArray:
	var key := ELArchive.key(path)
	if archive == "sfx" and key.begins_with("missionvoices/"):
		var own := voice_file(key.get_file().get_basename())
		if not own.is_empty(): return FileAccess.get_file_as_bytes(own)
	if archive == "regs" and key.begins_with("globalmap/" + CAMPAIGN.to_lower()):
		return _journey(int(key.get_file().get_basename().trim_prefix(CAMPAIGN.to_lower())) - 1)
	return super.read(archive, path)

## The recording of a text key in the player's language, else in the other
## one, else "".
func voice_file(key: String) -> String:
	var name: String = _voice_keys.get(key.to_lower(), "")
	if name.is_empty(): return ""
	for language: String in (["ru", "en"] if russian else ["en", "ru"]):
		var path := folder.path_join("voices/%s/%s.voice" % [language, name])
		if FileAccess.file_exists(path): return path
	return ""

## A chapter's dots in the form of the original GlobalMap\*.reg lists.
static func _journey(row: int) -> PackedByteArray:
	var points: Array = chapters()[row].get("journey", []) if row >= 0 and row < chapters().size() else []
	var bytes := PackedByteArray()
	bytes.resize(4 + points.size() * 8)
	bytes.encode_s32(0, points.size())
	for index in points.size():
		bytes.encode_s32(4 + index * 8, int(points[index][0]))
		bytes.encode_s32(8 + index * 8, int(points[index][1]))
	return bytes

func portrait(index: int) -> Texture2D:
	return _creature_portrait(index - CREATURE_FACE) if index >= CREATURE_FACE and index - CREATURE_FACE < _creature_faces.size() else super.portrait(index)

func fighters() -> Array[String]:
	return _creature_faces

func _creature_portrait(index: int) -> Texture2D:
	var code := _creature_faces[index]
	if not _small_faces.has(code):
		var full: Texture2D = _portraits.get("@" + code)
		# Until the studio has been there: the card art, whose heads stand a
		# little over the middle. Not kept, the real portrait may follow.
		if full == null:
			var card := art(code)
			return framed(_cell(card.get_image(), Vector2i(100, 70), Vector2(0.5, 0.33))) if card != null else null
		_small_faces[code] = framed(_cell(full.get_image(), Vector2i(100, 70)))
	return _small_faces.get(code)

## Campaign books grow and shrink, a creature carries any spells, and a
## hero's runes were checked when they were learned.
func matches(choice_data: Dictionary) -> bool:
	# Rivals of the other races use runes here too.
	if choice_data.get("faction") != COLOR: return ELAllodsCampaignRules.valid_places(self, choice_data.get("formulas", []))
	if choice_data.has("hero") and not leaders.has(choice_data.hero): return false
	var cards: Variant = choice_data.get("cards", [])
	if not cards is Array: return false
	for card: Variant in cards:
		if not card is String or not tables.CombatSpells.has(card) or Runes.is_rune(card): return false
	return ELAllodsCampaignRules.valid_places(self, choice_data.get("formulas", []))
