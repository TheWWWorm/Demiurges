## Modified for the EL1 Naval Worlds release, 18 November 2026.
class_name ELProfile
extends RefCounted
## Each edition owns its archives and caches. Identical card/asset names never
## resolve through another edition's mounted content. The one deliberate
## exceptions are chosen by the caller, never by a lookup: the first game's map
## can borrow the second game's battle dome and ship (ELAdventureView sources).
## Original FIG material table. Magic has its own full-bright override.
const FIGURE_MATERIALS := {17: "leather.mat", 18: "wood.mat", 19: "metal.mat", 20: "cloth.mat", 21: "skin.mat", 22: "stone.mat", 25: "metal.mat"}
var id := ""
var title := ""
var root := ""
var error := ""
var archives: Dictionary = {}
var tables: Dictionary = {}
var first_monster_definitions: Dictionary = {}
var texts: Dictionary = {}
## First game with the second game's card balance (ELSecondBalance): the
## cards played by the second game's values and rules, and their own values.
var second_cards: Dictionary = {}
var second_restore: Dictionary = {}
var _textures: Dictionary = {}
var _figure_diffuse: Dictionary = {}
var _files: Dictionary = {}
## Index keys ELCustomMaps added (imported maps and the .smp/.sbm aliases).
var _custom_keys: Array[String] = []
var asset_reads := 0
var model_resources: Dictionary = {}
var mounted_layers: Dictionary = {}
var _icons: Dictionary = {}
var sound_cache: Dictionary = {}
var sound_bytes := 0
var terrain_tiles: ELTileSet
var adventure_terrain_cache: Dictionary = {}
## Original cursor frames (ELCursors.load_set), decoded once per edition.
var cursor_cache: Dictionary = {}
var _prefetch: Array = []
var _prefetch_task := -1
## Interface button sounds by control name (ELUiSounds).
var button_sounds: Dictionary = {}
## The push buttons drawn with a check (OK) plate, by control name (ELCheckEnter).
var check_buttons: Dictionary = {}
## Where figures' skins are painted as metal (worked out on worker threads).
var metal_masks: ELMetalMasks
## Sharper icons and interface art (pictures prepared beforehand).
var icon_upscale: ELIconUpscale
## Second game: the release the installed card tables come from
## (ELPatch103.RELEASE_OLD or RELEASE_CURRENT; empty until read).
var second_release := ""
## Which content this profile holds: every new profile and every mount gets
## a newer one, so caches kept across profiles (ELCombatEffects) never serve
## an edition's replaced content.
var generation := 0
static var _last_generation := 0

func _init() -> void:
	_last_generation += 1
	generation = _last_generation

func mount(edition: String, folder: String) -> bool:
	_last_generation += 1
	generation = _last_generation
	error = ""
	archives.clear()
	tables.clear()
	first_monster_definitions.clear()
	texts.clear()
	second_cards.clear()
	second_restore.clear()
	_textures.clear()
	_figure_diffuse.clear()
	_icons.clear()
	sound_cache.clear()
	sound_bytes = 0
	terrain_tiles = null
	adventure_terrain_cache.clear()
	cursor_cache.clear()
	button_sounds.clear()
	_files.clear()
	model_resources.clear()
	mounted_layers.clear()
	second_release = ""
	asset_reads = 0
	if edition not in ["el1", "el2"]:
		error = "Unknown game edition: " + edition
		return false
	id = edition
	title = "Etherlords I" if edition == "el1" else "Etherlords II"
	root = folder.simplify_path()
	if not DirAccess.dir_exists_absolute(root):
		error = "Game folder does not exist: " + root
		return false
	_index(root, "")
	_custom_keys.clear()
	if edition == "el2": _custom_keys = ELCustomMaps.index(_files, root)
	for required in ["resources/figures.res", "resources/crfigures.res", "resources/textures.res", "resources/regs.res", "resources/text.res"]:
		if not _files.has(required):
			error = "Missing original content: " + required
			return false
	# Distinguish editions from their campaign structure, not an arbitrary filename.
	var marker := "campaigns/good.cpg" if id == "el1" else "campaigns/white.cpg"
	if not _files.has(marker):
		error = "This folder does not contain the selected game: " + title
		return false
	for name: String in ["figures", "crfigures", "textures", "regs", "text", "animdb", "sfx", "camera", "pfx", "fx", "scripts", "materials", "gp1tex"]:
		var paths: Array[String] = []
		# Numbered patch packs override the base; installation-root packs override
		# Resources. Resolution is per entry, so patches may contain only a few files.
		for directory: String in ["resources/", ""]:
			var patches: Array[String] = []
			var base := directory + name
			if _files.has(base + ".res"):
				paths.append(base + ".res")
			for candidate: String in _files:
				if candidate.begins_with(base) and candidate.ends_with(".res"):
					var suffix := candidate.trim_prefix(base).trim_suffix(".res")
					if not suffix.is_empty() and suffix.is_valid_int():
						patches.append(candidate)
			patches.sort_custom(func(a: String, b: String): return int(a.trim_prefix(base).trim_suffix(".res")) < int(b.trim_prefix(base).trim_suffix(".res")))
			paths.append_array(patches)
		var layers: Array[ELArchive] = []
		for path: String in paths:
			var arc := ELArchive.open(_files[path])
			if not arc.error.is_empty():
				if name in ["materials", "gp1tex"]: continue
				error = path + ": " + arc.error
				return false
			layers.append(arc)
		if not layers.is_empty():
			archives[name] = ELArchive.overlay(layers)
			mounted_layers[name] = paths
	var ta: ELArchive = archives.text
	for name: String in ta.entries:
		texts.merge(ELText.parse(ta.read(name)), true)
	# The French first game is an early release: texts later ones added.
	# Its Savage Desert is still in English (ELRestoredMissions has it).
	if id == "el1" and ELRemakeText.language(self) == "fr":
		texts.merge(ELRemakeFrench.ORIGINALS)
		for key: String in texts.keys():
			if key.begins_with("MT_S01_"): texts.erase(key)
	# The second game is played by its 1.03 rules; older texts describe them too.
	if id == "el2": ELPatch103.upgrade_texts(texts, release_is_old())
	if metal_masks != null: metal_masks.stop()
	metal_masks = ELMetalMasks.new(id)
	# Headless runs (checks, exports) build figures without drawing them.
	if DisplayServer.get_name() != "headless": metal_masks.precompute(self)
	icon_upscale = ELIconUpscale.new(id)
	icon_upscale.mount(self)
	return true

func table(name: String) -> Dictionary:
	if not tables.has(name): return adopt_table(name, ELRegistry.parse(read("regs", name + ".reg")))
	return tables[name]

## Publishes a table parsed elsewhere (a worker thread) from this profile's
## own data, normalised the way table() normalises it, and returns the kept
## table: the one already kept when there is one. Every table in `tables`
## goes through here, so a table reads the same whoever parsed it first.
## Main thread only.
func adopt_table(name: String, parsed: Dictionary) -> Dictionary:
	if tables.has(name): return tables[name]
	if id == "el2":
		# Release 1.01 tables are brought up to the 1.03 values (ELPatch103).
		if name.to_lower() == "combatspells" and second_release.is_empty(): second_release = ELPatch103.release(parsed)
		if ELPatch103.TABLES.has(name.to_lower()): ELPatch103.upgrade_table(name, parsed, release_is_old())
	elif name == "CombatSpells" and str(parsed.get("SPLK", {}).get("Class", "")) == "Sorcery":
		# The first French edition lists Ether Feeding as a one-time spell; the
		# rules (and every later edition) keep it on the hero as an enchantment.
		parsed.SPLK.Class = "Enchantment"
	elif name == "HeroTemplates":
		ELRestoredMissions.add_heroes(parsed)
	# Append the extra arena without changing existing scene indices.
	if name == "ScenesNames" and parsed.has("Blue.001") and not parsed.has("KinetsCity.001"):
		parsed["KinetsCity.001"] = {"ELKName": "ArenaKinetsCity"}
	elif name == "CombatSceneDB" and parsed.has("Blue.001") and not parsed.has("KinetsCity.001"):
		var blue: Dictionary = parsed["Blue.001"]
		var city := blue.duplicate(true)
		# Keep the mountain backdrop, clouds and music. The city owns its
		# terrain and props. The mountain waterfall has no place in town.
		for key in ["Sounds", "SoundsParams", "ParticlesCP", "Particles", "DetailTextureName"]:
			city.erase(key)
		# Use the mountain arena's ambient snowfall without its waterfall.
		city["Particles"] = ["CombatArenas/BlueSnow.pfx"]
		city["ParticlesCP"] = [0.0, 0.0, 0.0]
		city.merge({"CustomCity": true, "TerrainType": "snow", "Objects": [], "Textures": [], "PosRot": [], "ObjectTypes": [],
			"SunDirection": [6.0, 1.3, -5.5], "AmbColor": [182, 198, 226], "SunColor": [255, 247, 232]}, true)
		parsed["KinetsCity.001"] = city
	tables[name] = parsed
	return parsed

## Second game: whether the installed card tables are from release 1.01.
func release_is_old() -> bool:
	if id != "el2": return false
	if second_release.is_empty(): table("CombatSpells")
	return second_release == ELPatch103.RELEASE_OLD

func read(archive: String, entry: String) -> PackedByteArray:
	var a: ELArchive = archives.get(archive)
	if a == null:
		return PackedByteArray()
	asset_reads += 1
	return a.read(entry)

## MAT begins with a length-prefixed name followed by four RGBA values
## (diffuse, ambient, specular, emissive) and the specular exponent.
func figure_diffuse(material_id: int) -> Color:
	if not archives.has("materials") or not FIGURE_MATERIALS.has(material_id): return Color.WHITE
	if not _figure_diffuse.has(material_id):
		var bytes := read("materials", FIGURE_MATERIALS[material_id])
		var color := Color.WHITE
		if bytes.size() >= 2:
			var offset := 2 + bytes.decode_u16(0)
			if offset + 68 <= bytes.size():
				var rgba := Color(bytes.decode_float(offset), bytes.decode_float(offset + 4), bytes.decode_float(offset + 8), bytes.decode_float(offset + 12))
				if rgba.r >= 0.0 and rgba.r <= 1.0 and rgba.g >= 0.0 and rgba.g <= 1.0 and rgba.b >= 0.0 and rgba.b <= 1.0 and rgba.a >= 0.0 and rgba.a <= 1.0:
					color = rgba
		_figure_diffuse[material_id] = color
	return _figure_diffuse[material_id]

## Where a figure package is stored (ELArchive.locate).
func locate_figure(name: String) -> Array:
	for archive in ["crfigures", "figures"]:
		var a: ELArchive = archives[archive]
		if a.has(name):
			return a.locate(name)
	return []

func figure(name: String) -> PackedByteArray:
	for archive in ["crfigures", "figures"]:
		var a: ELArchive = archives[archive]
		if a.has(name):
			return read(archive, name)
	return PackedByteArray()

func texture(name: String) -> Texture2D:
	var key := ELArchive.key(name)
	if _textures.has(key):
		return _textures[key]
	var source := _texture_source(key)
	var decoded := _texture_decode(source)
	if decoded.is_empty(): return null
	return _texture_store(key, decoded)

## Where a texture is stored: {file, bytes, soft}. Reads the archive, so it
## stays on the main thread.
func _texture_source(key: String) -> Dictionary:
	var file := key if key.ends_with(".mmp") else key + ".mmp"
	for candidate: Array in _texture_candidates(file):
		var bytes := read(candidate[0], candidate[1])
		if not bytes.is_empty():
			# A finished sharp picture of the sheet, read with it (ELIconUpscale).
			var sharp := icon_upscale.sharp_path(candidate[1]) if icon_upscale != null and candidate[0] == "textures" else ""
			return {"file": file, "bytes": bytes, "soft": candidate[2], "entry": candidate[1], "sharp": sharp,
				"parts": icon_upscale.parts_of(candidate[1]) if not sharp.is_empty() else {}}
	return {"file": file, "bytes": PackedByteArray(), "soft": false, "entry": ""}

## Where a texture is stored, {location (ELArchive.locate), soft}, or {}.
func texture_location(name: String) -> Dictionary:
	var key := ELArchive.key(name)
	var file := key if key.ends_with(".mmp") else key + ".mmp"
	for candidate: Array in _texture_candidates(file):
		var a: ELArchive = archives.get(candidate[0])
		if a == null or not a.has(candidate[1]): continue
		var location := a.locate(candidate[1])
		if location.size() == 3 and int(location[2]) > 0: return {"location": location, "soft": candidate[2]}
	return {}

## Archive entries a texture may be stored as, in order: [archive, entry,
## soft alpha].
func _texture_candidates(file: String) -> Array:
	var candidates := [["textures", file, false]]
	if file.begins_with("interface/black/progress_panel_"):
		candidates.append(["gp1tex", file, false])
	# Tables name some textures without the Alpha or Alpha32 folder they are
	# stored in (the second game's map leaders, such as SmBlackFemale00 in
	# Heroes/Alpha): look there too, as the originals do.
	# Failing that, the closest stored variant: the full-size skin of a small
	# ("Sm") one, the first colour of a set ("_00") or a lord's main sheet.
	if "/" in file:
		var folder := file.get_base_dir()
		var base := file.get_file().get_basename()
		var names := [base]
		if base.begins_with("sm"): names.append(base.substr(2))
		for stem: String in names.duplicate(): names.append_array([stem + "_00", stem + "main"])
		# Hero rows may wear creature skins (the second game's Konung of Fire,
		# the elemental and spirit heroes, creature shapes) and creature rows
		# hero ones: the skin is in the other figure folder. The exact name in
		# either folder comes before the closest variants.
		var folders := [folder]
		var top := folder.get_slice("/", 0)
		var other: String = {"heroes": "creatures", "creatures": "heroes"}.get(top, "")
		if not other.is_empty(): folders.append(other + folder.substr(top.length()))
		for stems: Array in [[base], names.slice(1)]:
			for place: String in folders:
				for stem: String in stems:
					for sub in ["", "alpha", "alpha32"]:
						candidates.append(["textures", place.path_join(sub).path_join(stem + ".mmp"), sub == "alpha32"])
	return candidates

## Decodes a texture's bytes into its image and mipmaps: {image, one_bit,
## authored, soft} or empty. Touches nothing shared, so worker threads may
## run it.
static func _texture_decode(source: Dictionary) -> Dictionary:
	var bytes: PackedByteArray = source.get("bytes", PackedByteArray())
	var img := ELTexture.decode(bytes)
	if img == null: return {}
	var one_bit_alpha := bytes.decode_u32(32) == 1
	var authored: Image
	var coverage := false
	var category := String(source.file).get_slice("/", 0)
	# Arena fire and other Alpha sheets blend rather than testing alpha.
	# Check the resolved entry too: tables can omit the Alpha subfolder.
	var arena_blend := String(source.file).begins_with("combatscenes/alpha/") or String(source.get("entry", "")).begins_with("combatscenes/alpha/")
	if one_bit_alpha and String(source.file).begins_with("combatscenes/"):
		authored = ELTexture.authored_mask_mipmaps(bytes, img)
	if authored != null: img = authored
	elif one_bit_alpha and not arena_blend and not bool(source.soft) and not String(source.file).contains("/alpha32/") and category in ["heroes", "creatures", "terrainobjects", "combatscenes"]:
		# Model cutouts only: UI art, particles and soft-alpha skins blend
		# their alpha and must keep ordinary averaged mipmaps. Arena cutouts
		# use the originals' stronger threshold (ELArena.MASKED_ALPHA_CUTOFF).
		img = ELTexture.cutout_mipmaps(img, 201.0 / 255.0 if category == "combatscenes" else 0.5)
		coverage = true
	else: img.generate_mipmaps()
	var sharp: Image = null
	if authored == null and not String(source.get("sharp", "")).is_empty(): sharp = ELIconUpscale.load_sharp(source.sharp, bytes, img.get_size(), img, source.get("parts", {}))
	return {"image": img, "one_bit": one_bit_alpha, "authored": authored != null, "coverage": coverage, "levels": bytes.decode_u32(12), "soft": bool(source.soft), "entry": String(source.get("entry", "")), "sharp": sharp}

func _texture_store(key: String, decoded: Dictionary) -> Texture2D:
	var tex := ImageTexture.create_from_image(decoded.image)
	# Patched installations can supply a higher-resolution CombatSymbols
	# atlas. Every consumer addresses its 16 x 16 cells in original pixels.
	if decoded.get("entry") == "interface/combatsymbols.mmp":
		tex.set_size_override(Vector2i(256, 256))
	if decoded.one_bit: tex.set_meta(ELTexture.ONE_BIT_ALPHA, true)
	if decoded.authored: tex.set_meta(ELTexture.AUTHORED_MASK_MIPS, int(decoded.levels))
	elif bool(decoded.get("coverage", false)): tex.set_meta(ELTexture.COVERAGE_MASK_MIPS, decoded.image.get_mipmap_count() + 1)
	# Found in Alpha32: a soft-alpha skin (see ELModel.build).
	if decoded.soft: tex.set_meta("alpha32", true)
	_textures[key] = tex
	# Eligible art can draw a finished sharp picture (ELIconUpscale).
	if icon_upscale != null and not decoded.authored: icon_upscale.adopt(String(decoded.get("entry", "")), tex, decoded.image, decoded.get("sharp"))
	return tex

## Starts decoding `names` on worker threads (a loading screen's batch);
## poll finish_textures() each frame until it returns true.
func prefetch_textures(names: Array) -> void:
	_prefetch = []
	for name: Variant in names:
		var key := ELArchive.key(String(name))
		if key.is_empty() or _textures.has(key): continue
		var source := _texture_source(key)
		if PackedByteArray(source.bytes).is_empty(): continue
		source.key = key
		_prefetch.append(source)
	var jobs := _prefetch
	_prefetch_task = WorkerThreadPool.add_group_task(func(index: int): jobs[index].decoded = _texture_decode(jobs[index]), jobs.size()) if not jobs.is_empty() else -1

func finish_textures() -> bool:
	if _prefetch_task >= 0:
		if not WorkerThreadPool.is_group_task_completed(_prefetch_task): return false
		WorkerThreadPool.wait_for_group_task_completion(_prefetch_task)
		_prefetch_task = -1
	for job: Dictionary in _prefetch:
		if not _textures.has(job.key) and not Dictionary(job.get("decoded", {})).is_empty(): _texture_store(job.key, job.decoded)
	_prefetch = []
	return true

func text(key: String) -> String:
	if key == "ArenaKinetsCity": return "Город кинетов" if ELRemakeText.language(self) == "ru" else ELRemakeText.t("Kinet City", self)
	return ELTextFixes.apply(id, key, String(texts.get(key, key))).strip_edges()

func card_icon(card: String) -> Texture2D:
	if _icons.has(card):
		return _icons[card]
	_icons[card] = specialisation_icon() if specialisation_mark(card) else icon_at(int(table("CombatSpells").get(card, {}).get("Icon", 0)))
	return _icons[card]

## A specialisation's own combat mark (the first game's Blinding Illusion
## hold, Storm mastery's blessing) carries the specialisation's code, not a
## spell card's: no CombatSpells row gives it an icon, a name or a text.
func specialisation_mark(card: String) -> bool:
	return not table("CombatSpells").has(card) and table("HeroesSpecs").has(card)

## The icon the battle shows for a specialisation (ELCombatNotices): the
## second game's own specialisation cell, the first game's Mastery skill icon.
func specialisation_icon() -> Texture2D:
	if id != "el1": return icon_at(ELCombatNotices.OWN_SPECIALISATION_ICON)
	var index := int(ELHeroSkills.definition(self, ELCombatNotices.FIRST_SPECIALISATION_SKILL, 0).get("Icon", -1))
	if index < 0: return icon_at(0)
	var icon := AtlasTexture.new()
	icon.atlas = texture("Interface/Skills/icon_1")
	icon.region = Rect2((index / 5) * 50, (index % 5) * 50, 50, 50)
	icon.filter_clip = true
	return icon

## A cell of the original spell icon sheets by its global icon index, or one
## of the Expedition's own item pictures.
func icon_at(index: int) -> Texture2D:
	if index >= ELExpeditionLook.ICON_BASE: return ELExpeditionLook.item_at(index)
	var atlas := AtlasTexture.new()
	atlas.atlas = texture("Interface/Spells/icon_%02d" % (index / 25 + 1))
	# Original sheets store their 5 x 5 cells in column-major order.
	atlas.region = Rect2(((index % 25) / 5) * 50, (index % 5) * 50, 50, 50)
	atlas.filter_clip = true
	return atlas

func card_description(card: String) -> String:
	if specialisation_mark(card): return text(String(table("HeroesSpecs")[card].get("Desc", card)))
	var row: Dictionary = table("CombatSpells").get(card, {})
	return text(String(row.get("ToolTip", card)))

func portrait(index: int) -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture("Interface/heroes/photo_%02d" % (index / 6 + 1))
	atlas.region = Rect2(((index % 6) / 3) * 100, (index % 3) * 70, 100, 70)
	atlas.filter_clip = true
	return atlas

func file(relative: String) -> String:
	return _files.get(ELArchive.key(relative), "")

## Loose-file keys (lowercase, "/"-separated) under one folder of the original
## installation, sorted; e.g. files_under("Maps/").
func files_under(folder: String) -> PackedStringArray:
	var prefix := ELArchive.key(folder)
	var result := PackedStringArray()
	for key: String in _files:
		if key.begins_with(prefix): result.append(key)
	result.sort()
	return result

## Re-reads the custom maps (after an import or a copy into the maps folder).
func refresh_custom_maps() -> void:
	for key: String in _custom_keys: _files.erase(key)
	_custom_keys.clear()
	if id == "el2": _custom_keys = ELCustomMaps.index(_files, root)
	ELSingleScenario.clear_cache()

## The bytes of a script: the compiled chunk `name` + ".sobj" in the scripts
## archive, or else the loose text file `name` (custom maps). `name` may use
## backslashes, as script references in maps do.
func script_bytes(name: String) -> PackedByteArray:
	var key := ELArchive.key(name.strip_edges())
	if key.is_empty(): return PackedByteArray()
	var bytes := read("scripts", key + ".sobj") if archives.has("scripts") else PackedByteArray()
	if bytes.is_empty():
		var path := file(key)
		if not path.is_empty() and FileAccess.get_size(path) <= 16777216: bytes = FileAccess.get_file_as_bytes(path)
	return bytes

func _index(folder: String, relative: String) -> void:
	for path in DirAccess.get_files_at(folder):
		_files[ELArchive.key(relative + path)] = folder.path_join(path)
	for path in DirAccess.get_directories_at(folder):
		_index(folder.path_join(path), relative + path + "/")
