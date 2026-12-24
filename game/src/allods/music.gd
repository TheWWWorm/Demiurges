extends RefCounted
## The music of Evil Islands and Lost in Astral: stream/<name>.mp3 beside the
## games' res folders. The campaign's maps, its island map and every duel with
## the Allods play it in place of the host's tracks. Without those files every
## function here answers "nothing" and the host's own music plays.
##
## Evil Islands gives each of its lands calm tracks and tracks for fights
## (res/music.reg), and the originals here choose battle music by the
## battlefield. Both are kept: the battlefield's land picks the fight tracks.
##
## campaign.json may give a chapter its own choice:
##   "music": {"map": {"Green": [track, ...]},   by the map's theme colour
##             "talk": {"Normal": [track]},      by the mood of a conversation
##             "duels": {NAME KEY: [track]},     a named opponent's tracks
##             "island": [track]}                the island map before it
## A list is played in turn, the tracks that are not installed left out.
const Fetch = preload("res://src/allods/music_fetch.gd")

## Fight tracks by the land in the name of the battlefield's own music.
const FIGHTS := {
	"green": ["rage", "enemies", "atwar", "battle", "death", "combat"],
	"blue": ["bravery", "attack", "warrior", "victory"],
	"red": ["blood", "clash", "murder", "fight"],
	"black": ["death", "murder", "evil", "battle"],
	"fort": ["atwar", "warrior", "enemies", "combat"],
	"dungeon": ["evil", "murder", "death"],
	"astral": ["evil", "chance", "clash"],
	"ship": ["victory", "bravery", "clash"],
}
## Leaders of Lost in Astral bring that game's own fight tracks.
const ASTRAL := ["D12", "D13", "D14"]
const ASTRAL_FIGHTS := ["jcombat1", "jcombat2", "jcombat3", "jcombat4"]
const MAPS := {
	"green": ["gipath", "wild", "nature"], "blue": ["ingos", "cool", "winter"], "red": ["desert", "sand"],
	"black": ["horror", "crawler", "dungeon"], "colorless": ["kania", "cool"],
}
## The script library names a conversation's music by colour and mood.
const MOODS := {"s": "Normal", "c": "Precombat", "t": "Disturbance", "v": "Congratulation"}
const TALKS := {"Precombat": ["horror"], "Disturbance": ["dungeon"], "Congratulation": ["main"]}
const LAND_TALKS := {"green": ["village"], "blue": ["haven"], "red": ["east"], "black": ["briefing"]}

## Integrated loudness of the tracks (LUFS), measured to bring them to the
## level of the host's own music.
const LOUDNESS := {
	"attack": -15.3, "atwar": -16.8, "battle": -14.5, "blood": -16.4, "bravery": -16.3, "briefing": -25.7, "chance": -16.2, "clash": -16.6,
	"combat": -16.4, "cool": -23.3, "crawler": -21.0, "death": -17.4, "desert": -21.8, "dungeon": -20.0, "east": -24.3, "enemies": -16.4,
	"evil": -15.9, "fight": -15.7, "gipath": -22.3, "haven": -25.8, "horror": -20.9, "ingos": -23.4, "kania": -22.0, "main": -28.0,
	"murder": -16.5, "nature": -21.7, "rage": -13.4, "rest": -25.1, "sand": -22.6, "shop": -24.6, "victory": -16.7, "village": -27.7,
	"warrior": -16.5, "wild": -24.0, "winter": -21.8, "jambient1": -14.2, "jambient2": -13.0, "jbriefing": -24.1, "jcombat1": -10.2,
	"jcombat2": -14.6, "jcombat3": -13.9, "jcombat4": -12.6, "jfinal": -11.2, "jmenu": -13.2, "jshop": -14.3,
}
## What the host's tracks measure on average.
const BATTLE_LEVEL := {"el1": -22.0, "el2": -21.0}
const MAP_LEVEL := -21.0
const TALK_LEVEL := -20.0
const MENU_LEVEL := -20.0

## Seconds two tracks overlap, and the least time a track stays.
const FADE := 4.0
const STAY := 80.0

## The game-over sound of Evil Islands, and when it was last started.
const GAME_OVER := "@allods/gameover.wav"
static var mourned := -100000

static var _found := {}
static var _found_for: Array = []
static var _ends := {}


# --- Files ----------------------------------------------------------------------

## Track name -> file, from the games in use, else from any other copy here.
static func files(profile: ELProfile) -> Dictionary:
	if not profile is ELAllodsProfile: return {}
	var packs: Dictionary = (profile as ELAllodsProfile).packs
	var stamp := [packs.keys().map(func(key: String) -> String: return str(packs[key].root)), Fetch.done]
	if stamp == _found_for: return _found
	_found = {}
	_ends = {}
	_found_for = stamp
	for key: String in packs: _collect(str(packs[key].root))
	for key: String in packs:
		if _found.has("jcombat1" if key == "LiA" else "battle"): continue
		for path in ELAllodsGameFiles._candidates(profile, key):
			var folder := ELAllodsProfile.folder_for(path)
			if not folder.is_empty(): _collect(folder)
	return _found

static func _collect(folder: String) -> void:
	for place: String in [folder.get_base_dir(), folder]:
		if not DirAccess.dir_exists_absolute(place): continue
		for name in DirAccess.get_directories_at(place):
			if name.to_lower() != "stream": continue
			for file in DirAccess.get_files_at(place.path_join(name)):
				if file.get_extension().to_lower() == "mp3": _found.get_or_add(file.get_basename().to_lower(), place.path_join(name).path_join(file))
	for name: String in ["streamsn.reg", "Streamsn.reg", "STREAMSN.REG"]:
		if not _ends.is_empty() or not FileAccess.file_exists(folder.path_join(name)): continue
		var marks := ELRegistry.parse(FileAccess.get_file_as_bytes(folder.path_join(name)))
		for track: String in marks:
			if marks[track] is Dictionary and marks[track].get("Markers2") is int: _ends[track.to_lower().get_basename()] = marks[track].Markers2 / 44100.0

static func has(profile: ELProfile, names: Variant) -> Array[String]:
	var own := files(profile)
	var result: Array[String] = []
	if names is Array:
		for name: Variant in names:
			if own.has(str(name)): result.append(str(name))
	return result

## Looks for the music in the background where an earlier import left it out.
static func fetch(profile: ELProfile, tree: SceneTree) -> void:
	if profile is ELAllodsProfile and (not files(profile).has("battle") or ELAllodsArenas.offered(profile).is_empty()): Fetch.begin(profile, tree)


# --- Which track ------------------------------------------------------------------

## The fight tracks of a battle; `setup` is the duel's. An arena may name its
## own under "AllodsMusic".
static func battle(profile: ELProfile, arena: Dictionary, setup: Dictionary) -> Array[String]:
	if files(profile).is_empty(): return []
	var players: Variant = setup.get("players", [])
	var titles: Array = players.map(func(player: Variant) -> String: return str(player.get("title", "")) if player is Dictionary else "") if players is Array else []
	if setup.has("adventure"):
		for chapter: Dictionary in ELAllodsCampaignProfile.chapters():
			var duels: Dictionary = Dictionary(chapter.get("music", {})).get("duels", {})
			for key: String in duels:
				if key in titles or profile.text(key) in titles:
					var named := has(profile, duels[key])
					if not named.is_empty(): return named
	else:
		for code: Variant in setup.get("allods_picks", []):
			if str(code) in ASTRAL:
				var astral := has(profile, ASTRAL_FIGHTS)
				if not astral.is_empty(): return astral
	var own := has(profile, arena.get("AllodsMusic", []))
	if not own.is_empty(): return own
	var land := str(arena.get("Music", "")).to_lower()
	for name: String in FIGHTS:
		if land.contains(name): return has(profile, FIGHTS[name])
	return has(profile, FIGHTS.green)

## The tracks of a map theme ("ad_Green01").
static func theme(profile: ELProfile, chapter: Dictionary, name: String) -> Array[String]:
	var color := name.trim_prefix("ad_").rstrip("0123456789").to_lower()
	var own: Dictionary = Dictionary(chapter.get("music", {})).get("map", {})
	for key: String in own:
		if key.to_lower() != color: continue
		var chosen := has(profile, own[key])
		if not chosen.is_empty(): return chosen
	return has(profile, MAPS.get(color, []))

## The track of a conversation ("green_s"), "" for none.
static func talk(profile: ELProfile, chapter: Dictionary, name: String) -> String:
	var mood: String = MOODS.get(name.get_slice("_", 1).to_lower(), "")
	if mood.is_empty(): return ""
	var own: Dictionary = Dictionary(chapter.get("music", {})).get("talk", {})
	for names: Variant in [own.get(mood), TALKS.get(mood, LAND_TALKS.get(name.get_slice("_", 0).to_lower())), LAND_TALKS.green]:
		var chosen := has(profile, names)
		if not chosen.is_empty(): return chosen[0]
	return ""

## The track of the island map before a chapter, "" for none.
static func island(profile: ELProfile, chapter: Dictionary) -> String:
	var chosen := has(profile, Dictionary(chapter.get("music", {})).get("island", ["briefing"]))
	return "" if chosen.is_empty() else chosen[0]

## What brings a track to `level`, in dB.
static func trim(name: String, level: float) -> float:
	return clampf(level - float(LOUDNESS.get(name, level)), -14.0, 8.0)

## The sound of a lost battle or mission: Evil Islands' own where it is there,
## and none when it has only just been heard in the battle.
static func defeat_sound(profile: ELProfile, usual: String) -> String:
	if not profile is ELAllodsProfile or not (profile as ELAllodsProfile).has_sound(GAME_OVER): return usual
	if Time.get_ticks_msec() - mourned < 15000: return ""
	mourned = Time.get_ticks_msec()
	return GAME_OVER


# --- Loading ------------------------------------------------------------------------

static var _jobs: Array[Dictionary] = []

## Reads a track on a worker thread: parsing one takes up to ten milliseconds.
## The result's "stream" is there once ready() says so.
static func request(profile: ELProfile, name: String) -> Dictionary:
	var path: String = files(profile).get(name, "")
	var end := loop_end(name)
	var made := {}
	var job := {"made": made, "name": name}
	if OS.has_feature("web") and not OS.has_feature("threads"): read(path, end, made)
	else:
		job.task = WorkerThreadPool.add_task(read.bind(path, end, made), true, "Evil Islands music")
		_jobs.append(job)
	return job

## Where a track jumps back to its start, in seconds, 0 at its very end.
static func loop_end(name: String) -> float:
	return float(_ends.get(name, 0.0))

static func read(path: String, end: float, made: Dictionary) -> void:
	var stream := AudioStreamMP3.new()
	stream.data = FileAccess.get_file_as_bytes(path)
	stream.loop = true
	# Where the game itself jumps back: just short of the file's padding.
	if end > 1.0 and end < stream.get_length():
		stream.beat_count = 100
		stream.bpm = 6000.0 / end
	made.length = end if end > 1.0 else stream.get_length()
	made.stream = stream

static func ready(job: Dictionary) -> bool:
	if not job.has("task"): return job.made.has("stream")
	if not WorkerThreadPool.is_task_completed(job.task): return false
	_finish(job)
	return true

static func wait(job: Dictionary) -> AudioStreamMP3:
	_finish(job)
	return job.made.get("stream")

static func _finish(job: Dictionary) -> void:
	if not job.has("task"): return
	WorkerThreadPool.wait_for_task_completion(job.task)
	job.erase("task")
	_jobs.erase(job)

## Before the program closes, or an owner of these streams does.
static func settle() -> void:
	for job: Dictionary in _jobs.duplicate(): _finish(job)


## Tracks played in turn, starting anywhere in the list. The next one is read
## ahead, so a change never waits for the disk.
class Playlist:
	static var _last := ""
	var names: Array[String] = []
	## The track playing now, and how long it still stays.
	var name := ""
	var left := 0.0
	var length := 0.0
	var _profile: ELProfile
	var _at := 0
	var _job := {}

	func _init(profile: ELProfile, list: Array[String]) -> void:
		_profile = profile
		names = list
		var random := RandomNumberGenerator.new()
		random.randomize()
		_at = random.randi_range(0, names.size() - 1)
		if names[_at] == _last: _at = (_at + 1) % names.size()
		_job = _script().request(_profile, names[_at])

	static func _script() -> GDScript:
		return load("res://src/allods/music.gd")

	## The stream to change to now, or null.
	func step(delta: float) -> AudioStreamMP3:
		if not name.is_empty():
			if names.size() == 1: return null
			left -= delta
			if left > 0.0: return null
		if not _script().ready(_job): return null
		var stream: AudioStreamMP3 = _job.made.get("stream")
		if stream == null or stream.data.is_empty(): return null
		name = names[_at]
		_last = name
		length = float(_job.made.length)
		left = maxf(1.0, length * ceilf(STAY / maxf(length, 1.0)) - FADE)
		_at = (_at + 1) % names.size()
		_job = _script().request(_profile, names[_at]) if names.size() > 1 else {}
		return stream
