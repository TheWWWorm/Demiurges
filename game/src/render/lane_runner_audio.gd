class_name ELLaneRunnerAudio
extends Node
## Standalone runner audio, entirely from the selected game's files. The battle
## readout has no audio host. Music follows the land's colour; footfalls use the
## creatures' original run event frames and terrain samples.

const COLOURS := ["Green", "Blue", "Red", "Black"]
const TERRAINS := ["grass", "snow", "sand", "sand"]
const FADE_TIME := 0.8

var runner: ELLaneRunner
var profile: ELProfile
var settings := {"music": 0.55, "effects": 0.8}
var music: Array[AudioStreamPlayer] = []
var voices: Dictionary = {}
var tracks: Array[AudioStream] = []
var track_names: Array[String] = []
var sounds: Dictionary = {}
var steps: Dictionary = {}
var random := RandomNumberGenerator.new()
var _current := 0
var _track := ""
var _fade := 1.0
var _stopped := false

func build(data: ELProfile, game: ELLaneRunner, volumes: Dictionary) -> void:
	profile = data
	runner = game
	settings.merge(volumes, true)
	random.randomize()
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		music.append(player)
	for channel: String in ["hero", "orc", "hero_steps", "orc_steps", "move", "pickup"]:
		var player := AudioStreamPlayer.new()
		if channel == "pickup": player.max_polyphony = 2
		add_child(player)
		voices[channel] = player
	for colour: String in COLOURS:
		var stream: AudioStreamMP3
		var chosen := ""
		for name: String in ["co_" + colour + "01", "ad_" + colour + "01", "co_Green01"]:
			var path := profile.file("Resources/Music/" + name + ".mp3")
			if path.is_empty(): continue
			var bytes := FileAccess.get_file_as_bytes(path)
			if bytes.is_empty(): continue
			stream = AudioStreamMP3.new()
			stream.data = bytes
			stream.loop = true
			chosen = name
			break
		tracks.append(stream)
		track_names.append(chosen)
	for code: String in ["GBBR", "ORGD"]:
		var directory := str(profile.table("CombatCreatures").get(code, {}).get("SndDir", ""))
		if directory.is_empty(): continue
		var folder := "Creatures/" + directory + "/"
		for cue: String in ["hit", "death", "attack", "tap", "untap"]:
			sounds[code + "/" + cue] = ELAudio.sound(profile, folder + cue + ".wav")
		for terrain: String in ["grass", "snow", "sand"]:
			var samples: Array[AudioStream] = []
			for i in range(1, 8):
				var sample := ELAudio.sound(profile, folder + "steps/" + terrain + "/%d.wav" % i)
				if sample != null: samples.append(sample)
			steps[code + "/" + terrain] = samples
	sounds["pickup"] = ELAudio.sound(profile, "Magic/GainMana.wav")
	runner.action.connect(_action)
	if runner._hero != null:
		runner._hero.frame_event.connect(_footfall.bind("GBBR"))
		runner._hero.animation_started.connect(_animation.bind("GBBR"))
	if runner._orc != null:
		runner._orc.frame_event.connect(_footfall.bind("ORGD"))
		runner._orc.animation_started.connect(_animation.bind("ORGD"))
	apply_volumes(settings)
	_sync_music()

func _process(delta: float) -> void:
	if _stopped or runner == null: return
	for player: AudioStreamPlayer in music + voices.values(): player.stream_paused = not runner.active
	if not runner.active: return
	_sync_music()
	_fade = minf(1.0, _fade + delta / FADE_TIME)
	_music_volumes()
	if _fade >= 1.0: music[1 - _current].stop()

func _sync_music() -> void:
	var zone := runner.zone()
	if tracks[zone] == null or track_names[zone] == _track: return
	_track = track_names[zone]
	_current = 1 - _current
	var player := music[_current]
	player.stream = tracks[zone]
	_fade = 0.0
	_music_volumes()
	player.play()

func apply_volumes(values: Dictionary) -> void:
	settings.merge(values, true)
	_music_volumes()
	for player: AudioStreamPlayer in voices.values():
		player.volume_db = _effect_db(float(player.get_meta("gain", 1.0)))

func _music_volumes() -> void:
	var gain := ELAudio.option_gain(float(settings.music), profile.id)
	for i in music.size():
		music[i].volume_db = linear_to_db(maxf(0.0001, gain * (_fade if i == _current else 1.0 - _fade))) - 6.0

func _effect_db(gain: float) -> float:
	return linear_to_db(maxf(0.0001, ELAudio.option_gain(float(settings.effects), profile.id) * gain)) - 3.0

func _play(channel: String, stream: AudioStream, gain := 1.0) -> void:
	if _stopped or not runner.active or stream == null or float(settings.effects) <= 0.0: return
	var player: AudioStreamPlayer = voices[channel]
	# Preserve polyphony when consecutive mana pickups use the same sample.
	if player.stream != stream: player.stream = stream
	player.set_meta("gain", gain)
	player.volume_db = _effect_db(gain)
	player.play()

func _action(cue: StringName) -> void:
	match cue:
		&"jump":
			voices.hero_steps.stop()
			_play("move", sounds.get("GBBR/untap"), 0.5)
		&"duck": _play("move", sounds.get("GBBR/tap"), 0.45)
		&"pickup": _play("pickup", sounds.get("pickup"), 0.4)
		&"restart":
			for player: AudioStreamPlayer in voices.values(): player.stop()
			_sync_music()

func _animation(clip: String, code: String) -> void:
	var cue: String = {"uhit": "hit", "udeath": "death", "uattack": "attack"}.get(clip, "")
	if cue.is_empty(): return
	if code == "GBBR":
		voices.hero_steps.stop()
		voices.move.stop()
	_play("hero" if code == "GBBR" else "orc", sounds.get(code + "/" + cue))

func _footfall(clip: String, code: String) -> void:
	if clip not in ["crun", "cwalk"]: return
	var hero := code == "GBBR"
	if hero and (runner.phase == ELLaneRunner.Phase.OVER or runner.jump_age >= 0.0): return
	var samples: Array = steps.get(code + "/" + TERRAINS[runner.zone()], [])
	if samples.is_empty(): return
	var gain := 0.38
	if not hero:
		var gap := absf(runner._orc_holder.position.z - runner._hero_holder.position.z) if runner._hero_holder != null else ELLaneRunner.CHASE_BACK
		gain *= clampf(1.0 - gap / ELLaneRunner.CHASE_BACK, 0.0, 1.0)
	if gain <= 0.0: return
	_play("hero_steps" if hero else "orc_steps", samples[random.randi_range(0, samples.size() - 1)], gain)

func stop() -> void:
	_stopped = true
	for player: AudioStreamPlayer in music + voices.values():
		player.stop()
		player.stream = null

func _exit_tree() -> void:
	stop()
