extends SceneTree
## CPU-only checks of what the game hands the tracer's render half
## (res://addons/godot_pathtracer pt_effect.gd, which has checks of its own in
## its repository) and when: the order of the updates, resets between scenes,
## and that a released tracer stays released. No GPU device or resource.
const Candidate = preload("res://src/render/path_tracing.gd")
var checks := 0
var failures: Array[String] = []

class CpuEffect extends Candidate.Effect:
	var frees := 0
	func _apply_ops(_given: Array) -> void: pass
	func _free_all() -> void: frees += 1

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures.append(message)

func effect() -> CpuEffect:
	var result := CpuEffect.new()
	result._ready_state = Candidate.Effect.READY
	result._pending_history_reset = false
	result.history_reset = false
	result.enabled = true
	return result

func _initialize() -> void:
	_order_and_reset()
	_switch_immutable()
	_release()
	_failed()
	print("THREAD_ALIGNMENT_CHECK " + JSON.stringify({"checks": checks, "failures": failures, "gpu_used": false}))
	quit(0 if failures.is_empty() else 1)

func _order_and_reset() -> void:
	var e := effect()
	e.queue_layer(3, PackedByteArray([11, 12]))
	e.submit([["define", 1], ["pose", 1, PackedByteArray([21])]], [[1, Transform3D.IDENTITY, 1, 255]], {"id": "A"})
	check(e._ops == [["layer", 3, PackedByteArray([11, 12])], ["define", 1], ["pose", 1, PackedByteArray([21])]], "Texture layers go before the frame's own updates, in order")
	check(not e.history_reset, "An ordinary frame resets no history")
	e.reset_history()
	check(not e.history_reset, "A history reset waits for the next frame")
	e._ops = []
	e.queue_layer(4, PackedByteArray([13, 14]))
	e.queue_reset(false)
	e.submit([["define", 2]], [[2, Transform3D.IDENTITY, 1, 255]], {"id": "B"})
	check(e._ops == [["layer", 4, PackedByteArray([13, 14])], ["reset", false], ["define", 2]] and e._frame.id == "B", "A geometry reset keeps its place between earlier layers and later definitions")
	check(e.history_reset, "The next frame carries the history reset")
	e.history_reset = false
	e.queue_reset(true)
	e.submit([], [], {"id": "C"})
	check(e.history_reset, "The first frame of a new scene resets history")
	e.release()

func _switch_immutable() -> void:
	var e := effect()
	var tracer := Candidate.new()
	tracer._effect = e
	tracer._static_entries = [[101, Transform3D.IDENTITY, 1, 255], [102, Transform3D.IDENTITY, 1, 255]]
	var published: Array = tracer._static_entries
	e.submit([], [], {"id": "old-context", "statics": published})
	var camera := Camera3D.new()
	var world := Node3D.new()
	var sun := DirectionalLight3D.new()
	tracer._switch({"camera": camera, "root": world, "sun": sun, "environment": null, "effects": null, "arena": null})
	check(published.size() == 2 and tracer._static_entries.is_empty(), "Real context switch replaces the published statics array rather than clearing it")
	check(e._frame.statics.size() == 2 and e._frame.statics[0][0] == 101, "An old frame retains immutable static placements across the switch")
	check(e._ops.any(func(op: Array) -> bool: return op[0] == "reset"), "Actual switch queues its reset even before the next snapshot")
	e.release()
	tracer.free()
	camera.free()
	world.free()
	sun.free()

func _release() -> void:
	var e := effect()
	e.submit([["define", 4]], [[4, Transform3D.IDENTITY, 1, 255]], {"id": "last"})
	e.queue_layer(7, PackedByteArray([99]))
	e.release()
	check(e.state() == Candidate.Effect.RELEASED and e.frees == 1 and not e.enabled, "Release disables the compositor and frees once")
	check(e._ops.is_empty() and e._frame.is_empty() and e._instances.is_empty() and e._pending_ops.is_empty(), "Release lets the scene and unpublished updates go")
	e.release()
	e.queue_layer(1, PackedByteArray([1]))
	e.queue_reset()
	e.reset_history()
	e.submit([["define", 5]], [], {"id": "too-late"})
	e.prepare_soon()
	e.pump()
	e._render_callback(0, null)
	check(e.state() == Candidate.Effect.RELEASED and e.frees == 1 and e._ops.is_empty() and e._frame.is_empty() and e._pending_ops.is_empty(), "Late updates, set-up and surviving-camera callbacks cannot resurrect anything")
	var tracer := Candidate.new()
	tracer._effect = e
	tracer.set_enabled(true)
	check(not tracer.enabled, "Public enable refuses a terminally released Effect")
	tracer.free()

func _failed() -> void:
	var e := effect()
	e._ready_state = Candidate.Effect.FAILED
	e.queue_layer(1, PackedByteArray([1]))
	e.queue_reset()
	e.submit([["define", 9]], [], {"id": "after-failure"})
	check(e._ops.is_empty() and e._frame.is_empty() and e._pending_ops.is_empty(), "A failed tracer takes no more data")
	e.release()
	check(e.state() == Candidate.Effect.RELEASED, "Failure cleanup can retire terminally without retrying setup")
