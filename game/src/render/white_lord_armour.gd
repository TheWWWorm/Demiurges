class_name ELWhiteLordArmour
extends Node
## The first game's White Lord in his last battle (battle figure he501): he
## hangs from the white column at the back of his arena, cased in six shells,
## and comes down out of it as the battle opens (#408, #409).
##
## The original gives that figure, and no other, six more figures standing on
## its place (he506 to he511, one shell each). They play every clip the lord
## plays. A shell stays on while the lord's health, as a whole percentage of
## the health he first showed, is at or above its mark (SHELLS); below it the
## shell drops off with its own death clip, and should he heal back over the
## mark it is put on again. While the chest shell's mark holds (FREE_BELOW),
## the lord shows the still copies of his body and head and hides his moving
## body, head and hands; below it he moves free. As the battle is set up the
## lord and his shells play his descent from the column (the clip of the
## original's code INCOMING_CODE, "uincoming").

const LORD := "he501"
## Shell figures in the original's order, each with the health percentage it
## needs to stay on.
const SHELLS := [["he507", 90], ["he506", 75], ["he508", 60], ["he509", 45], ["he510", 30], ["he511", 30]]
## Below this health percentage (the chest shell's mark) the moving parts show.
const FREE_BELOW := 60
const STILL_PARTS := ["body_static", "head_static"]
const MOVING_PARTS := ["body", "head", "hands"]
## The original's clip code for the descent.
const INCOMING_CODE := 0x28c0000

var lord: ELModel
## The hero slot the lord stands in.
var side := -1
var _profile: ELProfile
var _texture := ""
## The health that counts as 100 percent.
var _reference := 1
var _health := 0
var _shown := false
## One shell figure per SHELLS row, or null while it is off.
var _shells: Array = []

## Whether `model` is the White Lord's last battle figure.
static func wears(profile: ELProfile, model: ELModel) -> bool:
	return profile.id == "el1" and model.template == LORD

## Dresses `model` (the lord, standing in hero slot `slot` and skinned with
## `texture`) for `health` out of `reference`. The original counts from the
## first health the lord shows, his health as the battle starts; a loaded
## battle counts from his maximum, the same unless revival halved it.
func setup(profile: ELProfile, model: ELModel, slot: int, texture: String, reference: int, health: int) -> void:
	_profile = profile
	lord = model
	side = slot
	_texture = texture
	_reference = maxi(1, reference)
	_shells.resize(SHELLS.size())
	# After the lord's own frame, so the shells take this frame's pose.
	process_priority = 1
	show_health(health)

## The lord's descent from the column, for a battle that has just begun.
func enter() -> void:
	var clip := lord.clip_for_code(INCOMING_CODE)
	if not clip.is_empty(): lord.play(clip)

## Puts shells on or lets them drop for the health the screen shows.
func show_health(health: int) -> void:
	if _shown and health == _health: return
	_shown = true
	_health = health
	var share := health * 100 / _reference
	for i in SHELLS.size():
		if share >= int(SHELLS[i][1]): _wear(i)
		else: _drop(i)
	var free := share < FREE_BELOW
	for part: String in STILL_PARTS:
		if lord.parts.has(part): lord.parts[part].visible = not free
	for part: String in MOVING_PARTS:
		if lord.parts.has(part): lord.parts[part].visible = free

## The shells now on the lord (for checks).
func worn() -> Array[String]:
	var result: Array[String] = []
	for i in SHELLS.size():
		if _shells[i] != null: result.append(String(SHELLS[i][0]))
	return result

func _wear(index: int) -> void:
	if _shells[index] != null or not is_instance_valid(lord): return
	var shell := ELModel.new()
	shell.idle_specials = false
	lord.get_parent().add_child(shell)
	if not shell.build(_profile, String(SHELLS[index][0]), _texture):
		shell.queue_free()
		return
	_shells[index] = shell
	_follow(shell)

## A dropped shell leaves the lord: it plays its own fall where it is, then goes.
func _drop(index: int) -> void:
	var shell: ELModel = _shells[index]
	if shell == null: return
	_shells[index] = null
	if not shell.play("udeath"):
		shell.queue_free()
		return
	shell.animation_finished.connect(func(_clip: String) -> void: shell.queue_free())

## Keeps a shell on the lord's place and in his clip and frame.
func _follow(shell: ELModel) -> void:
	shell.global_transform = lord.global_transform
	shell.visible = lord.is_visible_in_tree()
	var full := false
	if shell.clip != lord.clip and shell.has_clip(lord.clip):
		shell.play(lord.clip)
		full = true
	shell.playing = false
	shell.set_process(false)
	shell.frame = lord.frame
	shell.apply_frame(lord.frame, not full)

func _process(_delta: float) -> void:
	if not is_instance_valid(lord): return
	for shell: ELModel in _shells:
		if shell != null: _follow(shell)
