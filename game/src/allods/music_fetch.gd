extends Node
## Copies imported before the music and the arenas' maps were used lack their
## files. This reads only them, in the background, from the installer or disc
## image that is still among the downloads and puts them into that copy.
## Nothing is shown and nothing fails: without a source the host's music plays, and importing the game again
## brings the music too.

## Raised when music arrived, so that it is looked for again.
static var done := 0
static var _tried := {}
## Where the installer is looked for, "" for the downloads folder.
static var shelf := ""

var _thread: Thread
var _job: RefCounted
var _mutex := Mutex.new()
var _cancelled := false
var _stage := ""

static func begin(profile: ELAllodsProfile, tree: SceneTree) -> void:
	if tree == null: return
	for key: String in profile.packs:
		var home := str(profile.packs[key].root).get_base_dir()
		if home.get_base_dir().simplify_path() != ELAllodsGameFiles.import_base().simplify_path() or _tried.has(home) or _whole(key, home): continue
		_tried[home] = true
		var places := downloads(key)
		if places.is_empty(): continue
		var next := new()
		next.name = "AllodsMusicFetch" + key
		tree.root.add_child.call_deferred(next)
		next._stage = ELAllodsGameFiles.import_base().path_join("allods-import-%d" % Time.get_ticks_usec())
		next._thread = Thread.new()
		next._thread.start(next._work.bind(places, home, key), Thread.PRIORITY_LOW)

## Whether a copy has all that is fetched here. Only Evil Islands' own maps
## are fought on.
static func _whole(key: String, home: String) -> bool:
	return DirAccess.dir_exists_absolute(home.path_join("stream")) and (key != "EI" or DirAccess.dir_exists_absolute(home.path_join("maps")))

## The installer or first disc in the downloads folder or a folder in it.
static func downloads(key: String) -> Array[PackedStringArray]:
	var result: Array[PackedStringArray] = []
	if not (OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")): return result
	var base := shelf if not shelf.is_empty() else OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if base.is_empty() or not DirAccess.dir_exists_absolute(base): return result
	var folders := [base]
	for name in DirAccess.get_directories_at(base): folders.append(base.path_join(name))
	for folder: String in folders:
		for name in DirAccess.get_files_at(folder):
			var lower := name.to_lower()
			if key == "EI" and lower.match("setup_evil_islands*.exe"): result.append(PackedStringArray([folder.path_join(name)]))
			if key == "LiA" and lower.ends_with(".iso") and (folder.get_file().to_lower().contains("astral") or lower.contains("astral")): result.append(PackedStringArray([folder.path_join(name)]))
	return result

func _process(_delta: float) -> void:
	if _thread != null and _thread.is_alive(): return
	queue_free()

func _exit_tree() -> void:
	_mutex.lock()
	_cancelled = true
	if _job != null: _job.cancel()
	_mutex.unlock()
	if _thread != null: _thread.wait_to_finish()
	_thread = null

func _work(places: Array[PackedStringArray], home: String, key: String) -> void:
	for paths in places:
		var read := _extract(paths)
		if read:
			for name: String in ["stream", "maps"]:
				if DirAccess.dir_exists_absolute(_stage.path_join(name)) and not DirAccess.dir_exists_absolute(home.path_join(name)): DirAccess.rename_absolute(_stage.path_join(name), home.path_join(name))
			if not FileAccess.file_exists(home.path_join("res/streamsn.reg")): DirAccess.rename_absolute(_stage.path_join("res/streamsn.reg"), home.path_join("res/streamsn.reg"))
		ELContentLibrary.remove_tree(_stage)
		if read: _arrived.call_deferred(paths[0].get_file())
		if _cancelled or _whole(key, home): return

static func _arrived(source: String) -> void:
	done += 1
	ELCrashReport.trace("Evil Islands music read from %s" % source)

func _extract(paths: PackedStringArray) -> bool:
	var job: RefCounted
	if DirAccess.dir_exists_absolute(paths[0]) or paths[0].get_extension().to_lower() != "exe": job = ELAstralDiscs.open(paths)
	else: job = ELInnoSetup.open(paths[0], true)
	if not job.error.is_empty(): return false
	job.files.assign(job.files.filter(func(file: Dictionary) -> bool: return ELAllodsGameFiles.music(str(file.name).to_lower()) or ELAllodsArenas.reads(str(file.name).to_lower())))
	if job.files.is_empty() or DirAccess.make_dir_recursive_absolute(_stage) != OK: return false
	_mutex.lock()
	_job = job
	var stop := _cancelled
	_mutex.unlock()
	if stop: return false
	job.extract(_stage)
	while not job.finished(): OS.delay_msec(20)
	_mutex.lock()
	_job = null
	_mutex.unlock()
	return not _cancelled and str(job.failure()).is_empty()
