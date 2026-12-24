extends SceneTree
## Headless check of where the Allods get Evil Islands and Lost in Astral from
## (ELAllodsGameFiles) and of unpacking them (ELAllodsGameImport).
##
## - An installed Cursed Lands is found, its Unreal and its Godot version,
##   also after it imported its files again.
## - A chosen folder comes first; an empty choice stays empty.
## - Damaged, cancelled and unknown files change nothing.
## - With --source=<file or folder> (any number): real installers, discs and
##   data packs are unpacked and must hold every card's art. --keep leaves
##   the copies for a look. An installer or disc also brings the music, and a
##   copy imported without it gets it later by itself.
##
##   godot --headless --path game --script ../tools/allods_import_check.gd -- \
##       [--source=EI:setup_evil_islands_2.0.0.5.exe] [--source=LiA:"Evil Land 1.iso"]
##
## Needs Evil Islands and Lost in Astral folders in EI_REFERENCE and an empty
## user folder (APPDATA, LOCALAPPDATA), which it fills.

const Music := preload("res://src/allods/music.gd")
const Fetch := preload("res://src/allods/music_fetch.gd")
const EI := "evil-islands-en-native"
const LIA := "lia-1.02-native"
var failures := 0
var checks := 0
var host: ELProfile
var importer: ELAllodsGameImport
var ended := {}

func want(what: String, got: Variant, expected: Variant = true) -> void:
	checks += 1
	if got == expected: return
	failures += 1
	print("FAIL: %s: %s, expected %s" % [what, got, expected])

func write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	FileAccess.open(path, FileAccess.WRITE).store_string(text)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var reference := OS.get_environment("EI_REFERENCE")
	var ei := reference.path_join(EI)
	var lia := reference.path_join(LIA)
	OS.set_environment("EI_REFERENCE", "C:/none")
	host = ELProfile.new()
	host.root = "C:/none/Etherlords II"
	if FileAccess.file_exists(ELAllodsProfile.PATHS) or DirAccess.dir_exists_absolute(ELAllodsGameFiles.import_base()):
		print("FAIL: the user folder is not empty: " + OS.get_user_data_dir())
		quit(1)
		return
	_kinds(ei, lia)
	_cursed_lands(ei, lia)
	importer = ELAllodsGameImport.new()
	root.add_child(importer)
	importer.completed.connect(func(key: String, folder: String): ended = {"key": key, "folder": folder})
	importer.failed.connect(func(message: String): ended = {"error": message})
	await _refusals(ei)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="): await _real(arg.trim_prefix("--source="))
	print("ALLODS IMPORT: %d checks, %d failure(s)" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _kinds(ei: String, lia: String) -> void:
	want("Evil Islands is known", ELAllodsGameFiles.kind(ei), "EI")
	want("its res folder too", ELAllodsGameFiles.kind(ei.path_join("res")), "EI")
	want("Lost in Astral is known", ELAllodsGameFiles.kind(lia), "LiA")
	want("no folder", ELAllodsGameFiles.kind("C:/none"), "")
	want("an installed game is not imported", ELAllodsGameFiles.sources(ei).size(), 0)
	want("nothing chosen", ELAllodsGameFiles.sources("").size(), 0)

func _cursed_lands(ei: String, lia: String) -> void:
	want("nothing found", ELAllodsProfile.paths(host), {"EI": "", "LiA": ""})
	var godot := OS.get_user_data_dir().get_base_dir().path_join("Cursed Lands")
	write(godot.path_join("settings.cfg"), "[game]\n\nroot=\"%s\"\n\n[games]\n\ncursed_lands=\"%s\"\nlost_in_astral=\"%s\"\n" % [lia, ei, lia])
	want("the Godot version's games", ELAllodsProfile.paths(host), {"EI": ei, "LiA": lia})
	want("they are said to be its own", ELAllodsGameFiles.of_cursed_lands(ei))
	want("another folder is not", ELAllodsGameFiles.of_cursed_lands(reference_less(ei)), false)
	write(godot.path_join("settings.cfg"), "[game]\n\nroot=\"%s\"\n" % lia)
	want("its last opened game goes where it belongs", ELAllodsProfile.paths(host), {"EI": "", "LiA": lia})
	write(ELAllodsProfile.PATHS, JSON.stringify({"EI": "C:/none/game-123", "LiA": lia}))
	write(godot.path_join("settings.cfg"), "[games]\n\ncursed_lands=\"%s\"\n" % ei)
	want("a chosen folder that is gone is found anew", ELAllodsProfile.paths(host), {"EI": ei, "LiA": lia})
	write(ELAllodsProfile.PATHS, JSON.stringify({"LiA": ""}))
	write(godot.path_join("settings.cfg"), "[games]\n\ncursed_lands=\"%s\"\nlost_in_astral=\"%s\"\n" % [ei, lia])
	want("an empty choice stays empty", ELAllodsProfile.paths(host), {"EI": ei, "LiA": ""})
	DirAccess.remove_absolute(ELAllodsProfile.PATHS)
	DirAccess.remove_absolute(godot.path_join("settings.cfg"))
	var saved: String = ELAllodsGameFiles._unreal_folders()[0]
	write(saved.path_join("EICampaignRoots.cfg"), "cursed_lands=%s\nlost_in_astral=%s\n" % [ei, lia])
	want("the Unreal version's games", ELAllodsProfile.paths(host), {"EI": ei, "LiA": lia})
	DirAccess.remove_absolute(saved.path_join("EICampaignRoots.cfg"))
	write(saved.path_join("EIOptions-GameFolder.txt"), ei)
	want("the Unreal version's chosen folder", ELAllodsProfile.paths(host), {"EI": ei, "LiA": ""})
	DirAccess.remove_absolute(saved.path_join("EIOptions-GameFolder.txt"))
	# A copy it unpacked itself, known only by its place.
	var copy := saved.path_join("import-7/res")
	DirAccess.make_dir_recursive_absolute(copy)
	for name in ["database.res", "figures.res"]: DirAccess.copy_absolute(lia.path_join("res").path_join(name), copy.path_join(name))
	want("the Unreal version's imported copy", ELAllodsProfile.paths(host).LiA, saved.path_join("import-7"))
	ELContentLibrary.remove_tree(saved.path_join("import-7"))
	want("nothing is left", ELAllodsProfile.paths(host), {"EI": "", "LiA": ""})

func reference_less(path: String) -> String:
	return path + "-other"

func _import(sources: PackedStringArray) -> Dictionary:
	ended = {}
	importer.import_files(sources)
	while ended.is_empty(): await process_frame
	return ended

func _copies() -> int:
	return DirAccess.get_directories_at(ELAllodsGameFiles.import_base()).size()

func _refusals(ei: String) -> void:
	var folder := OS.get_user_data_dir().path_join("refused")
	write(folder.path_join("a.exe"), "MZ and nothing else")
	write(folder.path_join("a.iso"), "no disc")
	write(folder.path_join("a.eipack"), "EIPACK01")
	for name in ["a.exe", "a.iso", "a.eipack", "missing.exe"]:
		var result := await _import(PackedStringArray([folder.path_join(name)]))
		want(name + " is refused", result.has("error"))
		print("  %s: %s" % [name, result.get("error", "")])
	# A pack that names a file outside its folder, and one that is incomplete.
	for names: Array in [["res/../../out.res"], ["res/database.res"]]:
		var index := {}
		for name: String in names: index[name] = {"offset": 0, "size": 4}
		var header := JSON.stringify(index).to_utf8_buffer()
		var file := FileAccess.open(folder.path_join("b.eipack"), FileAccess.WRITE)
		file.store_buffer("EIPACK01".to_ascii_buffer())
		file.store_32(header.size())
		file.store_buffer(header)
		file.store_buffer("data".to_ascii_buffer())
		file.close()
		want("a pack with %s is refused" % [names], (await _import(PackedStringArray([folder.path_join("b.eipack")]))).has("error"))
	want("refused files leave nothing behind", _copies(), 0)
	ELContentLibrary.remove_tree(folder)

func _real(argument: String) -> void:
	var key := argument.get_slice(":", 0)
	var path := argument.substr(key.length() + 1)
	var sources := ELAllodsGameFiles.sources(path)
	want(path.get_file() + " is something to unpack", sources.size() > 0)
	var before := _copies()
	ended = {}
	importer.import_files(sources)
	for i in 5: await process_frame
	importer.cancelled = true
	while ended.is_empty(): await process_frame
	want("a cancelled import says so", ended.get("error", ""), "Import cancelled.")
	want("a cancelled import leaves nothing", _copies(), before)
	var began := Time.get_ticks_msec()
	var result := await _import(sources)
	want(path.get_file() + " is unpacked", result.get("error", ""), "")
	if result.has("error"): return
	var seconds := (Time.get_ticks_msec() - began) / 1000.0
	want("it is the right game", result.key, key)
	want("it is found again", ELAllodsGameFiles.imported(key)[0], result.folder)
	var pack := ELAllodsProfile.read_pack(result.folder, key == "LiA")
	want("every card has its art", pack.get("error", ""), "")
	want("it has its sounds", pack.has("sfx"))
	for name: String in ELAllodsGameFiles.REQUIRED + ELAllodsGameFiles.ALSO:
		want(path.get_file() + " gives " + name, FileAccess.file_exists(result.folder.path_join(name)))
	var movies := DirAccess.get_files_at(result.folder.path_join("movies")).size()
	print("  %s: %.1f s, %d movies, %s" % [path.get_file(), seconds, movies, result.folder.get_file()])
	pack.clear()
	if path.get_extension().to_lower() in ["exe", "iso"]: await _music(key, path, result.folder)
	ELAllodsGameFiles.clean({key: result.folder})
	want("only the newest copy is kept", ELAllodsGameFiles.imported(key).size(), 1)
	if not "--keep" in OS.get_cmdline_user_args(): ELContentLibrary.remove_tree(result.folder)


## The music comes with an import, and later into a copy that lacks it.
func _music(key: String, path: String, folder: String) -> void:
	var stream := folder.path_join("stream")
	var tracks := DirAccess.get_files_at(stream) if DirAccess.dir_exists_absolute(stream) else PackedStringArray()
	want(path.get_file() + " gives the music", tracks.size() >= 30)
	want("and where it repeats", FileAccess.file_exists(folder.path_join("res/streamsn.reg")))
	for name: String in Music.ASTRAL_FIGHTS if key == "LiA" else Music.FIGHTS.green: want("it has " + name, tracks.has(name + ".mp3"))
	ELContentLibrary.remove_tree(stream)
	DirAccess.remove_absolute(folder.path_join("res/streamsn.reg"))
	var old := ELAllodsProfile.new()
	old.packs = {key: {"root": folder.path_join("res")}}
	Fetch.shelf = path.get_base_dir() if key == "EI" else path.get_base_dir().get_base_dir()
	Fetch._tried.clear()
	var before := Fetch.done
	var began := Time.get_ticks_msec()
	Fetch.begin(old, self)
	want("nothing waits for it", Time.get_ticks_msec() - began < 200)
	while Fetch.done == before and Time.get_ticks_msec() - began < 120000: await process_frame
	# The editions differ in a few tracks, and the first installer found is read.
	var got := DirAccess.get_files_at(stream) if DirAccess.dir_exists_absolute(stream) else PackedStringArray()
	want("a copy without music gets it", got.size() >= 30)
	for name: String in Music.ASTRAL_FIGHTS if key == "LiA" else Music.FIGHTS.green: want("it gets " + name, got.has(name + ".mp3"))
	want("and its table", FileAccess.file_exists(folder.path_join("res/streamsn.reg")))
	want("no stage is left", Array(DirAccess.get_directories_at(ELAllodsGameFiles.import_base())).filter(func(name: String) -> bool: return name.begins_with("allods-import-")).size(), 0)
	print("  music: %d tracks, fetched later in %.1f s" % [tracks.size(), (Time.get_ticks_msec() - began) / 1000.0])
	for i in 5: await process_frame
