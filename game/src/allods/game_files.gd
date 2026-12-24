class_name ELAllodsGameFiles
extends RefCounted
## Where Evil Islands ("EI") and Lost in Astral ("LiA") can be found on this
## computer when the player has not chosen them: beside Etherlords, in the
## usual shop folders, in a copy imported here (ELAllodsGameImport), or the
## files an installed Cursed Lands uses, its Godot or its Unreal version.

const REQUIRED := ["res/database.res", "res/figures.res", "res/textures.res", "res/redress.res"]
## Besides those: sounds, spell pictures, the texts, the movies the campaign's
## card is drawn from, the music, and the maps of the arenas. Nothing else of the games is read.
const ALSO := ["res/sfx.res", "res/gfx.res", "res/texts.res"]
const NAMES := {
	"EI": ["Evil Islands", "Evil Islands Curse of the Lost Soul", "Evil Islands - Curse of the Lost Soul"],
	"LiA": ["Lost in Astral", "Evil Islands - Lost in Astral", "LiA"],
}
## The names Cursed Lands gives the two games.
const CAMPAIGNS := {"EI": "cursed_lands", "LiA": "lost_in_astral"}
const PACK_MAGIC := "EIPACK01"
static var _kinds := {}


## Whether an import keeps this lower-case, "/"-separated file.
static func wanted(name: String) -> bool:
	return name in REQUIRED or name in ALSO or music(name) or ELAllodsArenas.reads(name) or (name.get_base_dir() == "movies" and name.get_extension() == "bik")


## The music and the table of where its tracks repeat.
static func music(name: String) -> bool:
	return name == "res/streamsn.reg" or (name.get_base_dir() == "stream" and name.get_extension() == "mp3")


## Which game a folder holds: "EI", "LiA" or "". Only Lost in Astral has the
## second mosquito.
static func kind(path: String) -> String:
	var folder := ELAllodsProfile.folder_for(path)
	if folder.is_empty(): return ""
	var database := folder.path_join("database.res")
	var stamp := "%s:%d" % [database, FileAccess.get_modified_time(database)]
	if not _kinds.has(stamp):
		var archive := ELArchive.open(database)
		_kinds[stamp] = "" if not archive.has("units.udb") else "LiA" if archive.has("unmosk2.adb") else "EI"
	return _kinds[stamp]


## The folder of `key` ("EI" or "LiA") found on this computer, or "".
static func find(host: ELProfile, key: String) -> String:
	for path in _candidates(host, key):
		if kind(path) == key: return path
	return ""


static func _candidates(host: ELProfile, key: String) -> Array[String]:
	var result: Array[String] = [OS.get_environment("EVIL_ISLANDS_PATH" if key == "EI" else "LIA_PATH")]
	var shelves: Array[String] = [host.root.get_base_dir()]
	if OS.has_feature("windows"):
		shelves.append("C:/GOG Games")
		for variable in ["ProgramFiles(x86)", "ProgramFiles"]:
			var base := OS.get_environment(variable).replace("\\", "/")
			if not base.is_empty(): shelves.append_array([base.path_join("GOG Galaxy/Games"), base.path_join("GOG.com"), base.path_join("Steam/steamapps/common")])
	for shelf in shelves:
		for name: String in NAMES[key]: result.append(shelf.path_join(name))
	result.append_array(imported(key))
	result.append_array(cursed_lands(key))
	var reference := OS.get_environment("EI_REFERENCE")
	if reference.is_empty(): reference = ELAllodsProfile.workspace().path_join("../local/runtime/reference").simplify_path()
	if key == "LiA": result.append(reference.path_join("lia-1.02-native"))
	else:
		for language in ["en", "ru", "de"]: result.append(reference.path_join("evil-islands-" + language + "-native"))
	return result.filter(func(path: String) -> bool: return not path.is_empty())


# --- Cursed Lands -------------------------------------------------------------

## The folders an installed Cursed Lands plays `key` from, best first.
static func cursed_lands(key: String) -> Array[String]:
	var result: Array[String] = []
	for folder in _unreal_folders():
		for line in _lines(folder.path_join("EICampaignRoots.cfg")):
			if line.get_slice("=", 0).strip_edges() == CAMPAIGNS[key]: result.append(line.substr(line.find("=") + 1).strip_edges())
		result.append_array(_lines(folder.path_join("EIOptions-GameFolder.txt")))
		result.append_array(_unpacked(folder))
	for folder in _godot_folders():
		var settings := ConfigFile.new()
		if settings.load(folder.path_join("settings.cfg")) == OK:
			for path: Variant in [settings.get_value("games", CAMPAIGNS[key], ""), settings.get_value("game", "root", "")]:
				if path is String: result.append(folder.path_join(path.trim_prefix("user://")) if path.begins_with("user://") else path)
		result.append_array(_unpacked(folder))
	return result


## The copies Cursed Lands unpacked itself (game, game-<n>, import-<n>).
static func _unpacked(folder: String) -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(folder): return result
	for name in DirAccess.get_directories_at(folder):
		if name == "game" or name.begins_with("game-") or name.begins_with("import-"): result.append(folder.path_join(name))
	return result


static func _lines(path: String) -> PackedStringArray:
	if not FileAccess.file_exists(path): return PackedStringArray()
	var result := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		if not line.strip_edges().is_empty(): result.append(line.strip_edges())
	return result


## CURSED_LANDS_APPDATA and CURSED_LANDS_LOCALAPPDATA name the player's real
## folders where a launcher script moved APPDATA to keep saves apart.
static func _godot_folders() -> Array[String]:
	var result: Array[String] = [OS.get_user_data_dir().get_base_dir().path_join("Cursed Lands")]
	var moved := OS.get_environment("CURSED_LANDS_APPDATA").replace("\\", "/")
	if not moved.is_empty(): result.append(moved.path_join("Godot/app_userdata/Cursed Lands"))
	return result


static func _unreal_folders() -> Array[String]:
	var result: Array[String] = []
	var own := OS.get_environment("CURSED_LANDS_USER_DIR").replace("\\", "/")
	if not own.is_empty(): result.append(own.path_join("Saved"))
	if OS.has_feature("windows"):
		for variable in ["LOCALAPPDATA", "CURSED_LANDS_LOCALAPPDATA"]:
			var base := OS.get_environment(variable).replace("\\", "/")
			if not base.is_empty(): result.append(base.path_join("CursedLandsUE/Saved"))
	else:
		var config := OS.get_environment("XDG_CONFIG_HOME")
		if config.is_empty(): config = OS.get_environment("HOME").path_join(".config")
		result.append(config.path_join("Epic/CursedLandsUE/Saved"))
	return result


## Whether `path` is one an installed Cursed Lands uses (for the screen's note).
static func of_cursed_lands(path: String) -> bool:
	if path.is_empty(): return false
	for key: String in CAMPAIGNS:
		for folder in cursed_lands(key):
			if folder.simplify_path().to_lower() == path.simplify_path().to_lower(): return true
	return false


# --- Copies imported here -------------------------------------------------------

static func import_base() -> String:
	return OS.get_user_data_dir().path_join("content")


## Imported copies of `key`, newest first.
static func imported(key: String) -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(import_base()): return result
	var names := Array(DirAccess.get_directories_at(import_base())).filter(func(name: String) -> bool: return name.begins_with("allods-%s-" % key.to_lower()))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) > 0)
	for name: String in names: result.append(import_base().path_join(name))
	return result


## Removes imported copies that newer ones replaced. A copy still open in this
## or another running game cannot be moved (Windows) and stays for next time.
static func clean(used: Dictionary) -> void:
	for key: String in CAMPAIGNS:
		var copies := imported(key)
		if not used.get(key, "") in copies: continue
		for folder in copies:
			if folder == used[key]: continue
			var old := import_base().path_join("allods-old-%d" % Time.get_ticks_usec())
			if DirAccess.rename_absolute(folder, old) == OK: ELContentLibrary.remove_tree(old)


# --- What the player chose ------------------------------------------------------

## The installer, data pack or discs a chosen file or folder stands for, to be
## imported; empty when it is an installed game or nothing known.
static func sources(path: String) -> PackedStringArray:
	if path.is_empty(): return PackedStringArray()
	if FileAccess.file_exists(path):
		# One file of a disc stands for the whole of it.
		return PackedStringArray([path.get_base_dir() if path.get_extension().to_lower() in ["cab", "hdr"] else path])
	if not DirAccess.dir_exists_absolute(path) or not ELAllodsProfile.folder_for(path).is_empty(): return PackedStringArray()
	var result := PackedStringArray()
	if _has(path, "data1.hdr") or _has(path.path_join("res"), "speech.res"): result.append(path)
	for name in DirAccess.get_directories_at(path):
		if _has(path.path_join(name), "data1.hdr"): result.append(path.path_join(name))
	for name in DirAccess.get_files_at(path):
		if name.get_extension().to_lower() == "iso": result.append(path.path_join(name))
	if not result.is_empty(): return result
	for name in DirAccess.get_files_at(path):
		if name.get_extension().to_lower() == "eipack" or name.to_lower().match("setup_evil_islands*.exe"): return PackedStringArray([path.path_join(name)])
	return result


static func _has(folder: String, lower: String) -> bool:
	if not DirAccess.dir_exists_absolute(folder): return false
	for name in DirAccess.get_files_at(folder):
		if name.to_lower() == lower: return true
	return false
