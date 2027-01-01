class_name ELThronesAudio
extends ELBattleAudio
## The sounds of a war seen from above: what happens in view is heard at full
## level, everything else the quieter the further it lies outside the view, and
## beyond REACH not at all. Sounds follow the camera while they play. When all
## voices are taken, the loudest are kept.

## How far outside the view a sound still carries, in metres.
const REACH := 45.0
## Quieter than this is not played.
const LEAST := 0.03
## The same file at once in so many places; more would only be a roar.
const ALIKE := 2
## A war makes far more noise than an ear can use. The same file waits this long
## before it plays again, a thunderclap or a zap much longer, and no more than
## RATE sounds start in a second; what lies out of view counts double.
const GAP := 0.3
const SLOW := {"light": 4.0, "zap": 4.0, "thunder": 4.0, "storm": 4.0, "arrow": 1.1, "expl": 1.0, "fire": 1.0}
const RATE := 6.0
const AHEAD := 4.0
const NEAR := 24.0
const FAR := 112.0
## What is left of the level with the camera at its highest.
const HIGH := 0.72

## The corners of what the camera sees, as places of the picture (ELThronesLand).
var view := PackedVector2Array()
## How far the camera stands from the ground.
var height := 60.0
## Where the sound that is being started comes from; null for one without a place.
var _place: Variant = null
## When each file last started, and how many sounds may start now.
var _last := {}
var _budget := AHEAD
var _clock := 0.0

static func gap_of(path: String) -> float:
	var name := path.to_lower()
	for word: String in SLOW:
		if name.contains(word): return float(SLOW[word])
	return GAP

## How loud a place is, 0 to 1, before the mixer's own curve.
func nearness(at: Vector3) -> float:
	var level := lerpf(1.0, HIGH, clampf((height - NEAR) / (FAR - NEAR), 0.0, 1.0))
	if view.size() < 3: return level
	var spot := ELThronesLand.to_field(at)
	if Geometry2D.is_point_in_polygon(spot, view): return level
	var far := INF
	for n in view.size(): far = minf(far, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, view[n], view[(n + 1) % view.size()])))
	return level * pow(maxf(0.0, 1.0 - far / REACH), 1.5)

## Left and right as on the screen; never wholly on one side.
func stereo_pan(source: Vector3) -> float:
	if view.size() < 4: return 0.0
	var spot := ELThronesLand.to_field(source)
	var middle := (view[0].x + view[1].x + view[2].x + view[3].x) * 0.25
	var half := maxf(8.0, (absf(view[1].x - view[0].x) + absf(view[2].x - view[3].x)) * 0.25)
	return clampf((spot.x - middle) / half, -1.0, 1.0) * 0.6

func play(path: String, spatial_gain := 1.0, loop := false) -> bool:
	if _place == null: return super(path, spatial_gain, loop)
	var at: Vector3 = _place
	# The view decides, not a duel's radii round its small arena.
	var level := nearness(at)
	_pan_source = null
	if level < LEAST: return false
	var cost := 1.0 if level > 0.6 else 2.0
	if _clock - float(_last.get(path, -99.0)) < gap_of(path) or _budget < cost: return false
	if not _make_room(path, ELAudio.placed_gain(level, edition)): return false
	_pan_source = at
	if not super(path, level, loop): return false
	_last[path] = _clock
	_budget -= cost
	if is_instance_valid(_last_voice) and is_equal_approx(float(_last_voice.get_meta("spatial_gain", -1.0)), ELAudio.placed_gain(level, edition)): _last_voice.set_meta("place", at)
	return true

## Whether this sound may play: a louder one takes the voice of the quietest.
func _make_room(path: String, level: float) -> bool:
	var alike: Array[AudioStreamPlayer] = []
	var free := false
	for voice in voices:
		if not voice.playing:
			free = true
			voice.set_meta("place", null)
		elif String(voice.get_meta("path", "")) == path: alike.append(voice)
	if free and alike.size() < ALIKE: return true
	var weakest: AudioStreamPlayer = null
	for voice: AudioStreamPlayer in alike if alike.size() >= ALIKE else voices:
		if weakest == null or float(voice.get_meta("spatial_gain", 1.0)) < float(weakest.get_meta("spatial_gain", 1.0)): weakest = voice
	if weakest == null or float(weakest.get_meta("spatial_gain", 1.0)) >= level: return false
	weakest.stop()
	weakest.set_meta("place", null)
	return true

func _process(delta: float) -> void:
	super(delta)
	# By the real clock: a faster war must not be a louder one.
	var real := delta / maxf(0.01, Engine.time_scale)
	_clock += real
	_budget = minf(AHEAD, _budget + real * RATE)
	for voice in voices:
		if not voice.playing or voice.get_meta("place", null) == null: continue
		var at: Vector3 = voice.get_meta("place")
		var level := ELAudio.placed_gain(nearness(at), edition)
		voice.set_meta("spatial_gain", level)
		voice.volume_db = linear_to_db(maxf(0.0001, ELAudio.option_gain(float(settings.effects), edition) * level)) - 3.0
		ELAudio.set_pan(voice.bus, stereo_pan(at), edition)

func _from(model: Node) -> void:
	_place = (model as Node3D).global_position if is_instance_valid(model) and model is Node3D else null

func unit(model: Node, action: String) -> void:
	_from(model)
	super(model, action)
	_place = null

func hit(attacker: Node, target: Node) -> void:
	_from(target)
	super(attacker, target)
	_place = null

func trigger(card: String, target: Node3D = null) -> void:
	_from(target)
	super(card, target)
	_place = null

func effect(name: String, target: Node3D = null) -> void:
	_from(target)
	super(name, target)
	_place = null

## An effect at a place where no figure stands.
func effect_at(name: String, at: Vector3) -> void:
	_place = at
	super.effect(name)
	_place = null
