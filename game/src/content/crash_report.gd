class_name ELCrashReport
extends Node
## Logs and crash reports, adapted from the Cursed Lands engine (Apache-2.0).
## Godot writes every print and error to user://logs/godot.log (file logging
## is on for every platform but the web; earlier runs' logs are kept as
## godot<date>.log). `trace` adds one line at each step of a session (game
## loaded, battle start and end, map, save, load, settings), so the last lines
## tell where a run stopped.
## A running session keeps a marker, user://crash/running_<pid>.cfg, with its
## system and session information. A clean quit removes it; a marker left at
## the next start means that session ended unexpectedly, and the game offers a
## report to save or copy (ELCrashReportBox). On Android and iOS a session
## closed by the system while in the background, or after losing the focus
## (closed from the recent apps), is not a crash and is only noted in the log.
## On Android 11 and later the system keeps a record of how each process
## ended (a native crash and its signal, low memory, not responding …); the
## previous session's record goes into the report as "exit". Every session
## also keeps the device's total and free memory and the game's own.
## Reports go where the player can find them: Android → the shared Download
## folder, else the app's Documents folder; a computer → Downloads, else
## Documents; user://reports last; the web → a browser download.

const DIR := "user://crash"
const LOG_DIR := "user://logs"
const LOG_FILE := "user://logs/godot.log"
const CLIP_LINES := 200
const FILE_LINES := 5000
const MARK_PREFIX := "running_"

static var instance: ELCrashReport
## Checks: where reports are saved instead of the player's folders.
static var save_dir_override := ""
## Off on the web: a closed tab never quits cleanly, and there is no log file.
static var enabled := not OS.has_feature("web")
## Android / iOS: a marker left without the focus is a close from the recent
## apps, not a crash. Checks set it on a computer.
static var handheld := OS.has_feature("mobile")
## Checks: stands in for the system's exit record of a process (see exit_record).
static var exit_source: Callable

## Android's exit reasons (ApplicationExitInfo), by their number.
const EXIT_REASONS := ["unknown", "the game exited by itself", "killed by a signal", "killed by the system: low memory",
	"crash in Java code", "native crash", "not responding (ANR)", "start-up failure", "a permission changed",
	"excessive resource use", "closed by a user request", "stopped by the user", "a dependency died",
	"killed by the system (other)", "killed while frozen", "package state changed", "package updated",
	"memory limit", "anomaly"]
const EXIT_SELF := 1
const EXIT_SIGNALED := 2
const EXIT_NATIVE_CRASH := 5
## Ends that are not a fault of the game: a force stop or a close asked for
## by the user, a package change or update.
const EXIT_BY_REQUEST := [10, 11, 15, 16]
const SIGNALS := {4: "SIGILL", 5: "SIGTRAP", 6: "SIGABRT", 7: "SIGBUS", 8: "SIGFPE", 9: "SIGKILL", 11: "SIGSEGV", 13: "SIGPIPE", 15: "SIGTERM"}

## The previous session that ended unexpectedly ({} = none), with "log" = its
## log file. Offered once.
var previous := {}
var info := {}
## Returns a short summary of the player's options for the report.
var options_summary: Callable
var graphics_diagnostics: Callable
## The battle on screen ({} = none): its state and, where the battle is
## recorded, its seed, options and every action so far, so a reported play
## (a computer opponent's odd move) can be restored and played again.
var battle_diagnostics: Callable
var _marker := ""
var _done := false
var _write_due := false
var _written_at := -1000000
const NOTE_QUIET_MS := 250

## One line for the log at a step of the session; never per frame. The log
## is flushed at each line (application/run/flush_stdout_on_print).
static func trace(what: String) -> void:
	print("[trace %s +%dms] %s" % [Time.get_time_string_from_system(), Time.get_ticks_msec(), what])
	note(what)

func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "CrashReport"
	if not enabled: return
	var sid := "%08x%04x" % [randi(), Time.get_ticks_usec() & 0xffff]
	info = {"session": sid, "pid": OS.get_process_id(), "started": Time.get_datetime_string_from_system(false, true),
		"started_unix": int(Time.get_unix_time_from_system()), "state": "foreground", "focus": "in", "where": _first_place if not _first_place.is_empty() else "(start)", "last": "", "settled": false}
	_collect()
	trace("session %s: Demiurges %s, %s, %s, %s" % [sid, info.version, info.os, info.gpu, info.renderer])
	previous = scan(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(DIR)
	_marker = DIR.path_join("%s%d.cfg" % [MARK_PREFIX, OS.get_process_id()])
	_write()
	get_tree().create_timer(SETTLED_S, true, false, true).timeout.connect(_settle)

func _settle() -> void:
	info.settled = true
	_write()

## Version, system, graphics and options.
func _collect() -> void:
	info.version = String(ProjectSettings.get_setting("application/config/version", "?"))
	info.engine = String(Engine.get_version_info().get("string", ""))
	info.os = "%s %s" % [OS.get_name(), OS.get_version()]
	if OS.get_distribution_name() != "" and OS.get_distribution_name() != OS.get_name():
		info.os += " (%s)" % OS.get_distribution_name()
	info.device = OS.get_model_name()
	info.cpu = "%s × %d" % [OS.get_processor_name(), OS.get_processor_count()]
	_memory()
	info.gpu = "%s %s" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name()]
	info.gpu_api = RenderingServer.get_video_adapter_api_version()
	info.renderer = "%s / %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()]
	var hz := DisplayServer.screen_get_refresh_rate()
	info.screen = "%s @ %s Hz, window %s" % [DisplayServer.screen_get_size(), "%.0f" % hz if hz > 0.0 else "?", DisplayServer.window_get_size()]
	info.locale = OS.get_locale()
	if options_summary.is_valid(): info.options = String(options_summary.call())

## Total, free and used memory go into the session: the device's, and the
## game's own. A number the system does not give is -1 (total) or left out.
func _memory() -> void:
	var now := memory()
	info.memory_mb = int(now.get("physical_mb", -1))
	if now.has("available_mb"): info.memory_free_mb = int(now.available_mb)
	if now.has("used_mb"): info.memory_used_mb = int(now.used_mb)

## The device's total ("physical_mb") and free ("available_mb") memory and the
## game's own ("used_mb"), in MB; a number that is not known is left out. Where
## the engine has no numbers (Android) the system's memory table gives them.
static func memory() -> Dictionary:
	var out := {}
	var system := OS.get_memory_info()
	if int(system.get("physical", -1)) > 0: out.physical_mb = int(system.physical) >> 20
	# Windows: "available" is the commit left (page file included), "free" the memory itself.
	var free := int(system.get("free" if OS.has_feature("windows") else "available", -1))
	if free > 0: out.available_mb = free >> 20
	if not (out.has("physical_mb") and out.has("available_mb")):
		var table := meminfo(_memory_table())
		for key: String in table:
			if not out.has(key): out[key] = table[key]
	# The engine counts its own memory in debug builds only; Android counts the native heap in every build.
	var used := _android_heap() if OS.has_feature("android") else int(OS.get_static_memory_usage())
	if used > 0: out.used_mb = used >> 20
	return out

## "physical_mb" and "available_mb" from the text of /proc/meminfo.
static func meminfo(text: String) -> Dictionary:
	var out := {}
	for line: String in text.split("\n"):
		var key := "physical_mb" if line.begins_with("MemTotal:") else ("available_mb" if line.begins_with("MemAvailable:") else "")
		if key.is_empty(): continue
		var amount := int(line.get_slice(":", 1).strip_edges().get_slice(" ", 0))
		if amount > 0: out[key] = amount >> 10
	return out

## The first lines of /proc/meminfo ("" where there is none). The engine's
## file access does not reach it on Android; Java's does.
static func _memory_table() -> String:
	var text := ""
	if OS.has_feature("android"):
		var reader: Variant = JavaClassWrapper.wrap("java.io.RandomAccessFile")
		var table: Variant = reader.RandomAccessFile("/proc/meminfo", "r") if reader != null else null
		if table == null: return ""
		for i in 4:
			var line: Variant = table.readLine()
			if line == null: break
			text += str(line) + "\n"
		table.close()
	elif OS.has_feature("linuxbsd"):
		var table := FileAccess.open("/proc/meminfo", FileAccess.READ)
		if table == null: return ""
		for i in 4: text += table.get_line() + "\n"
	return text

## Android: bytes the game's native heap holds.
static func _android_heap() -> int:
	var debug: Variant = JavaClassWrapper.wrap("android.os.Debug")
	return int(debug.getNativeHeapAllocatedSize()) if debug != null else 0

## The system's record of how process `pid` ended, {} when there is none:
## "reason" and "status" (ApplicationExitInfo), "description", "pss_kb" and
## "rss_kb" (the process memory at its end), "time_ms". Android 11 and later.
static func exit_record(pid: int) -> Dictionary:
	if exit_source.is_valid(): return exit_source.call(pid)
	if pid <= 0 or not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"): return {}
	var version: Variant = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if version == null or int(version.SDK_INT) < 30: return {}
	var context: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var manager: Variant = context.getSystemService("activity") if context != null else null
	if manager == null: return {}
	var records: Variant = manager.getHistoricalProcessExitReasons(context.getPackageName(), pid, 1)
	if records == null or int(records.size()) < 1: return {}
	# Not records.get(0): the engine's own Object.get() would answer first.
	var record: Variant = records.iterator().next()
	if record == null: return {}
	var description: Variant = record.getDescription()
	return {"reason": int(record.getReason()), "status": int(record.getStatus()), "description": "" if description == null else str(description),
		"pss_kb": int(record.getPss()), "rss_kb": int(record.getRss()), "time_ms": int(record.getTimestamp())}

## An exit record as report lines: "exit" (the reason, with the signal of a
## crash or kill, or the code of an exit), "exit_detail" (the system's
## description) and "exit_memory" (the process memory at its end).
static func exit_lines(raw: Dictionary) -> Dictionary:
	if not raw.has("reason"): return {}
	var reason := int(raw.reason)
	var status := int(raw.get("status", 0))
	var text: String = EXIT_REASONS[reason] if reason >= 0 and reason < EXIT_REASONS.size() else "reason %d" % reason
	if reason == EXIT_SIGNALED or (reason == EXIT_NATIVE_CRASH and status > 0):
		text += " (signal %d%s)" % [status, (" " + str(SIGNALS[status])) if SIGNALS.has(status) else ""]
	elif reason == EXIT_SELF: text += " (code %d)" % status
	var out := {"exit": text, "exit_reason": reason}
	var detail := str(raw.get("description", "")).strip_edges()
	if not detail.is_empty(): out.exit_detail = detail
	var parts := PackedStringArray()
	if int(raw.get("pss_kb", 0)) > 0: parts.append("pss %d MB" % (int(raw.pss_kb) >> 10))
	if int(raw.get("rss_kb", 0)) > 0: parts.append("rss %d MB" % (int(raw.rss_kb) >> 10))
	if not parts.is_empty(): out.exit_memory = ", ".join(parts)
	return out

## The report lines for how a left `session` ended. A record from before the
## session started belongs to an earlier process with the same number.
static func _exit_of(session: Dictionary) -> Dictionary:
	var raw := exit_record(int(session.get("pid", -1)))
	var since := int(session.get("started_unix", 0))
	if raw.is_empty() or (since > 0 and int(raw.get("time_ms", 0)) / 1000 < since): return {}
	return exit_lines(raw)

## Markers left by sessions that did not quit cleanly (not `own_pid`, not a
## game still running) are removed; returns the newest one that was in the
## foreground (a crash), with "log" = its log file and how the system says
## it ended ("exit" …, see exit_lines), or {}. A session the system closed on
## the user's request or for an update is not a crash.
static func scan(own_pid: int, folder := DIR) -> Dictionary:
	var best := {}
	if not DirAccess.dir_exists_absolute(folder): return best
	for file in DirAccess.get_files_at(folder):
		if not (file.begins_with(MARK_PREFIX) and file.ends_with(".cfg")): continue
		var config := ConfigFile.new()
		var path := folder.path_join(file)
		if config.load(path) != OK:
			DirAccess.remove_absolute(path)
			continue
		var pid := int(config.get_value("session", "pid", -1))
		if instance != null and path == instance._marker: continue
		if pid != own_pid and alive(pid): continue
		var session := {}
		for key in config.get_section_keys("session"):
			session[key] = config.get_value("session", key)
		DirAccess.remove_absolute(path)
		session.merge(_exit_of(session))
		var ended := (" (system: %s)" % session.exit) if session.has("exit") else ""
		if int(session.get("exit_reason", -1)) in EXIT_BY_REQUEST:
			trace("previous session %s was closed on request (not a crash)%s" % [session.get("session", "?"), ended])
			continue
		if String(session.get("state", "")) != "foreground":
			trace("previous session %s was closed by the system in the background (not a crash)%s" % [session.get("session", "?"), ended])
			continue
		if handheld and String(session.get("focus", "")) == "out":
			trace("previous session %s was closed without the focus, from the recent apps (not a crash)%s" % [session.get("session", "?"), ended])
			continue
		if best.is_empty() or String(session.get("updated", "")) > String(best.get("updated", "")):
			best = session
	if not best.is_empty():
		best.log = find_log(String(best.get("session", "")))
		trace("previous session %s ended unexpectedly in %s%s; its log: %s" % [best.get("session", "?"), best.get("where", "?"),
			(" (system: %s)" % best.exit) if best.has("exit") else "", best.log])
	return best

## Seconds within which an unexpected end of a battle or a map counts as a
## start-up crash.
const EARLY_CRASH_S := 60
## Seconds after which a session has started: its marker then says "settled",
## and an end outside a battle or a map is no start-up crash, however early
## its marker was last written.
const SETTLED_S := 10.0
static var _first_place := ""
## The renderer a start-up crash happened on when renderer_fallback() moved
## the choice back to Compatibility ("" = no fallback); the crash box says so.
static var renderer_fell_back := ""

## The newest session that ended unexpectedly in the foreground: {updated,
## renderer, where, uptime}, or {} when there is none. Unlike scan(), the
## markers stay for the report.
static func newest_ended(own_pid: int, folder := DIR) -> Dictionary:
	var best := {}
	if not DirAccess.dir_exists_absolute(folder): return best
	for file in DirAccess.get_files_at(folder):
		if not (file.begins_with(MARK_PREFIX) and file.ends_with(".cfg")): continue
		var config := ConfigFile.new()
		if config.load(folder.path_join(file)) != OK: continue
		var pid := int(config.get_value("session", "pid", -1))
		if pid == own_pid or alive(pid): continue
		if String(config.get_value("session", "state", "")) != "foreground": continue
		if handheld and String(config.get_value("session", "focus", "")) == "out": continue
		var session := {"pid": pid, "started_unix": int(config.get_value("session", "started_unix", 0))}
		# As scan() has it: an end the system asked for is not the game failing.
		if int(_exit_of(session).get("exit_reason", -1)) in EXIT_BY_REQUEST: continue
		var updated := String(config.get_value("session", "updated", ""))
		if best.is_empty() or updated > String(best.updated):
			best = {"updated": updated, "renderer": String(config.get_value("session", "renderer", "")),
				"where": String(config.get_value("session", "where", "")), "uptime": int(config.get_value("session", "uptime_s", 0)),
				"effects": String(config.get_value("session", "effects", "?")), "settled": config.get_value("session", "settled") if config.has_section_key("session", "settled") else null}
	return best

## The rendering method ("forward_plus", "mobile") of the newest session that
## ended unexpectedly while starting (before it had settled, or in a battle or
## a map in its first minute) on a Vulkan renderer; "" when there is none.
## Unlike scan(), the markers stay for the report.
static func early_vulkan_crash(own_pid: int, folder := DIR) -> String:
	var best := newest_ended(own_pid, folder)
	if best.is_empty(): return ""
	var early := int(best.uptime) < EARLY_CRASH_S
	if best.settled is bool:
		# Not settled: still starting, however long the start took.
		if not best.settled: early = true
		elif not (best.where.begins_with("battle") or best.where.begins_with("map")): early = false
	# A marker of an older version: its first menu was still "(start)".
	elif best.where == "(start)": early = true
	if not early: return ""
	var method := String(best.renderer).get_slice(" / ", 0).strip_edges()
	return "" if method in ["", "gl_compatibility"] else method

## At start, before the chosen renderer is applied: when the previous session
## crashed while starting on Vulkan and Vulkan is the player's choice (the
## renderer, or an upscaler that needs it), the choice goes back to
## Compatibility so the game keeps starting; the crash box says so once.
## True when `values` changed (the caller saves them).
static func renderer_fallback(values: Dictionary, own_pid := OS.get_process_id(), folder := DIR) -> bool:
	if not enabled: return false
	var vulkan_chosen := int(values.get("renderer", 0)) == 1 or int(values.get("upscaler", 0)) != 0 or bool(values.get("frame_generation", false))
	if not vulkan_chosen: return false
	var method := early_vulkan_crash(own_pid, folder)
	if method.is_empty(): return false
	values.renderer = 0
	# Not the player's choice: the launcher may pick Vulkan again once its
	# graphics check passes.
	values.renderer_auto = true
	values.path_tracing = false
	values.upscaler = 0
	values.frame_generation = false
	values.ray_reconstruction = false
	renderer_fell_back = method
	print("Previous start ended unexpectedly on %s: renderer back to Compatibility" % method)
	return true

## The optional extras ELEffectLook draws effects with, which ask more of a
## device than the picture the originals had.
const EFFECT_EXTRAS := ["bloom", "soft_particles", "spell_light"]
## The extras effects_fallback() has just turned off, for the crash box to
## name once; empty when none were.
static var effects_fell_back := PackedStringArray()

## The extras this session is drawing with, kept in its marker so that a
## session which ends unexpectedly says what it was using: one that was not
## using an extra cannot have been brought down by it. ELEffectLook calls
## this whenever the preferences are applied.
static func effects_in_use(keys: PackedStringArray) -> void:
	if instance == null or not enabled: return
	var text := ",".join(keys)
	if String(instance.info.get("effects", "")) == text: return
	instance.info.effects = text
	instance._write()

## At start: when the previous session ended unexpectedly while it was
## drawing a battle or a map, the optional effect extras (ELEffectLook) go
## off, so a device their lighting overwhelms keeps playing. A session that
## ended in a menu says nothing about them and leaves them alone. The player
## may turn them on again in Options, Graphics.
## True when `values` changed (the caller saves them).
static func effects_fallback(values: Dictionary, own_pid := OS.get_process_id(), folder := DIR) -> bool:
	if not enabled: return false
	var best := _ended_in_play(own_pid, folder)
	if best.is_empty(): return false
	var reset := PackedStringArray()
	for key: String in suspect_effects(best):
		if bool(values.get(key, false)):
			values[key] = false
			reset.append(key)
	if reset.is_empty(): return false
	effects_fell_back = reset
	print("Previous session ended unexpectedly in %s with %s: turned off" % [best.where, ", ".join(reset)])
	return true

## The extras a session that ended unexpectedly could have been brought down
## by: the ones it was drawing with. A marker from a version that did not
## record them says "?", and then every extra is suspect.
static func suspect_effects(session: Dictionary) -> PackedStringArray:
	var listed := String(session.get("effects", "?"))
	if listed == "?": return PackedStringArray(EFFECT_EXTRAS)
	var was := listed.split(",", false)
	var out := PackedStringArray()
	for key: String in EFFECT_EXTRAS:
		if key in was: out.append(key)
	return out

## The previous session when it ended unexpectedly while a battle or a map
## was drawn, else {}.
static func _ended_in_play(own_pid: int, folder: String) -> Dictionary:
	var best := newest_ended(own_pid, folder)
	if best.is_empty(): return {}
	var where := String(best.get("where", ""))
	return best if where.begins_with("battle") or where.begins_with("map") else {}

## Whether the previous session ended unexpectedly while playing with an
## extra in use, which stops ELHardwareCheck switching the extras on again in
## the same start. It cannot go by effects_fell_back, which the crash box
## clears as soon as it has said it.
static func crashed_in_play(own_pid := OS.get_process_id(), folder := DIR) -> String:
	var best := _ended_in_play(own_pid, folder)
	if best.is_empty() or suspect_effects(best).is_empty(): return ""
	return String(best.where)

## A process `pid` runs (Linux / Android: /proc). Elsewhere a second game
## window's marker counts as left.
static func alive(pid: int) -> bool:
	return pid > 0 and (OS.has_feature("linuxbsd") or OS.has_feature("android")) and DirAccess.dir_exists_absolute("/proc/%d" % pid)

## The earlier log that holds session `sid`, else the newest earlier log.
static func find_log(sid: String) -> String:
	var logs := older_logs()
	for path: String in logs.slice(0, 4):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null and file.get_buffer(mini(file.get_length(), 65536)).get_string_from_utf8().contains("session " + sid):
			return path
	return logs[0] if not logs.is_empty() else ""

## Earlier runs' logs (Godot renames godot.log at each start), newest first.
static func older_logs() -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(LOG_DIR): return out
	for file in DirAccess.get_files_at(LOG_DIR):
		if file.ends_with(".log") and file != LOG_FILE.get_file(): out.append(LOG_DIR.path_join(file))
	out.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	return out

static func tail(path: String, count: int) -> String:
	if path.is_empty() or not FileAccess.file_exists(path): return "(no log file)\n"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return "(log not readable)\n"
	var size := file.get_length()
	var take := mini(size, count * 400)
	file.seek(size - take)
	var lines := file.get_buffer(take).get_string_from_utf8().split("\n")
	if take < size and lines.size() > 0: lines.remove_at(0)
	if lines.size() > count: lines = lines.slice(lines.size() - count)
	return "\n".join(lines)

## The last step and where the player was go into the marker. A step after
## a quiet spell is written at once (a long load that follows may never
## return); a burst of steps (a long battle's turn can discard twenty spells
## and cast as many) is written once, at the end of the frame.
static func note(what: String) -> void:
	if instance == null or instance._marker.is_empty() or instance._done: return
	instance.info.last = what
	if instance._write_due: return
	if Time.get_ticks_msec() - instance._written_at >= NOTE_QUIET_MS:
		instance._write()
		return
	instance._write_due = true
	instance._write.call_deferred()

## Where the player is (menu, battle, map …), kept in the marker.
static func where(place: String) -> void:
	if not enabled: return
	if instance == null:
		# The first menu opens before the report joins the tree.
		_first_place = place
		return
	if instance.info.get("where", "") == place: return
	instance.info.where = place
	trace("now in " + place)

func _write() -> void:
	_write_due = false
	if _marker.is_empty() or _done: return
	_written_at = Time.get_ticks_msec()
	info.updated = Time.get_datetime_string_from_system(false, true)
	info.uptime_s = Time.get_ticks_msec() / 1000
	_memory()
	var config := ConfigFile.new()
	for key: String in info:
		config.set_value("session", key, info[key])
	config.save(_marker)

func _notification(what: int) -> void:
	if not enabled or _marker.is_empty(): return
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			info.state = "background"
			trace("app paused (background)")
		NOTIFICATION_APPLICATION_RESUMED:
			info.state = "foreground"
			trace("app resumed")
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			info.focus = "out"
			if handheld: trace("app focus out")
			else: _write()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			info.focus = "in"
			_write()
		NOTIFICATION_OS_MEMORY_WARNING:
			trace("system memory warning")

func _exit_tree() -> void:
	clean_exit()

## The session ends normally: its marker goes.
func clean_exit() -> void:
	if _done or _marker.is_empty(): return
	trace("clean exit")
	_done = true
	DirAccess.remove_absolute(_marker)

## Checks: as if the session were killed (the marker stays); `paused`: in the
## background; `focus_out`: after losing the focus.
func simulate_kill(paused: bool, focus_out := false) -> void:
	info.state = "background" if paused else "foreground"
	info.focus = "out" if focus_out else "in"
	_write()
	_done = true

static func _info_text(title: String, session: Dictionary) -> String:
	var text := "== %s ==\n" % title
	for key in ["session", "version", "engine", "os", "device", "cpu", "memory_mb", "memory_free_mb", "memory_used_mb", "gpu", "gpu_api", "renderer",
			"screen", "locale", "options", "started", "updated", "uptime_s", "where", "last", "state", "focus", "exit", "exit_detail", "exit_memory"]:
		if session.has(key): text += "%s: %s\n" % [key, session[key]]
	return text

## The report: the previous session that ended unexpectedly (`prev`, may be
## {}) with its log, then this session's information and log; `lines` per log.
func report_text(prev: Dictionary, lines: int) -> String:
	_collect()
	var text := "Demiurges report, %s\n\n" % Time.get_datetime_string_from_system(false, true)
	if not prev.is_empty():
		text += _info_text("Previous session (ended unexpectedly)", prev)
		text += "\n== Log of the previous session: %s ==\n%s\n" % [String(prev.get("log", "")).get_file(), tail(String(prev.get("log", "")), lines)]
	text += "\n" + _info_text("This session", info)
	if graphics_diagnostics.is_valid():
		var graphics: Dictionary = graphics_diagnostics.call()
		if not graphics.is_empty(): text += "\n== Graphics SDK status ==\n" + JSON.stringify(graphics, "\t") + "\n"
	# The file only: the clipboard copy stays short enough to paste.
	if battle_diagnostics.is_valid() and lines >= FILE_LINES:
		var battle: Dictionary = battle_diagnostics.call()
		if not battle.is_empty(): text += "
== Battle in progress ==
" + JSON.stringify(JSON.from_native(battle)) + "
"
	if prev.is_empty():
		var older := older_logs()
		if not older.is_empty():
			text += "\n== Log of the previous run: %s ==\n%s\n" % [String(older[0]).get_file(), tail(older[0], lines / 2)]
	text += "\n== Log of this session: %s ==\n%s\n" % [LOG_FILE.get_file(), tail(LOG_FILE, lines if prev.is_empty() else lines / 4)]
	return text

## Folders a player can open, best first.
static func save_dirs() -> PackedStringArray:
	var out := PackedStringArray()
	if save_dir_override != "":
		out.append(save_dir_override)
		return out
	if OS.has_feature("android"):
		out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS, true))
		out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS, false))
	else:
		out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
		out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS))
	out.append(ProjectSettings.globalize_path("user://reports"))
	return out

## Writes the report; returns the file's full path, or "" if no folder took it.
func save_report(prev: Dictionary) -> String:
	var text := report_text(prev, FILE_LINES)
	var file_name := "Demiurges-report-%s.txt" % Time.get_datetime_string_from_system(false, false).replace(":", "").replace("-", "").replace("T", "-")
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file_name, "text/plain")
		trace("report downloaded: " + file_name)
		return file_name
	for folder in save_dirs():
		if folder.is_empty(): continue
		if not DirAccess.dir_exists_absolute(folder):
			# Never create the player's shared folders.
			if folder != save_dir_override and not folder.ends_with("reports"): continue
			DirAccess.make_dir_recursive_absolute(folder)
		var path := folder.path_join(file_name)
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			trace("report: %s not writable (%s)" % [folder, error_string(FileAccess.get_open_error())])
			continue
		file.store_string(text)
		file.close()
		if FileAccess.file_exists(path):
			trace("report saved: " + path)
			return path
	return ""

func copy_report(prev: Dictionary) -> void:
	DisplayServer.clipboard_set(report_text(prev, CLIP_LINES))
	trace("report copied to the clipboard")
