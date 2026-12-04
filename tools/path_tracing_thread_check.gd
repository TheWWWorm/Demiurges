extends SceneTree
## CPU-only execution-order checks for PT frame submission. The executor
## models the RenderingServer queue; it never creates a GPU device or resource.
const Candidate = preload("res://src/render/path_tracing.gd")
var checks := 0
var failures: Array[String] = []

class DeferredEffect extends Candidate.Effect:
	var commands: Array[Callable] = []
	var frees := 0

	func _enqueue_render(command: Callable) -> void:
		commands.append(command)

	func _free_all() -> void:
		frees += 1
		super._free_all()

	func next() -> void:
		commands.pop_front().call()

	func drain() -> void:
		while not commands.is_empty(): next()

	func record_draw(records: Array) -> void:
		records.append({"ops": _ops.duplicate(true), "instances": _instances.duplicate(true), "frame": _frame.duplicate(true), "history": history_reset})
		_ops = []
		history_reset = false

## The queue itself must not be a member of the Effect: that would retain
## its owner accidentally and miss the last-reference shutdown race.
class ExternalQueue:
	static var commands: Array[Callable] = []
	static var events: Array[String] = []
	static func next() -> void:
		var command: Callable = commands.pop_front()
		command.call()
		command = Callable() # Drop bound owners before checking weak references.

class ExternallyQueuedEffect extends Candidate.Effect:
	func _enqueue_render(command: Callable) -> void: ExternalQueue.commands.append(command)
	func _accept_packet(ops: Array, instances: Array, frame: Dictionary, reset: bool) -> void:
		super._accept_packet(ops, instances, frame, reset)
		ExternalQueue.events.append(str(_frame.get("id", "missing")))
	func _free_all() -> void:
		ExternalQueue.events.append("retired")
		super._free_all()

func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + message)
	if not ok: failures.append(message)

func alive(reference: WeakRef) -> bool:
	# Keep get_ref's temporary strong Variant off the caller's lifetime stack.
	return reference.get_ref() != null

func effect() -> DeferredEffect:
	var result := DeferredEffect.new()
	result._ready_state = Candidate.Effect.READY
	result._pending_history_reset = false
	result.history_reset = false
	return result

func _initialize() -> void:
	_order_and_reset()
	_boundaries()
	_switch_immutable()
	_release()
	_external_owner()
	_failed()
	print("THREAD_ALIGNMENT_CHECK " + JSON.stringify({"checks": checks, "failures": failures, "gpu_used": false}))
	quit(0 if failures.is_empty() else 1)

func _order_and_reset() -> void:
	var e := effect()
	var draws := []
	e.queue_layer(3, PackedByteArray([11, 12]))
	e.submit([["define", 1], ["pose", 1, PackedByteArray([21])]], [[1, Transform3D.IDENTITY]], {"id": "A"})
	check(e._ops.is_empty() and e._frame.is_empty() and e.commands.size() == 1, "Main submission does not alter the currently rendering mailbox")
	e.commands.append(e.record_draw.bind(draws))
	e.reset_history()
	check(not e.history_reset, "Main reset request cannot reset or race the preceding draw")
	e.queue_layer(4, PackedByteArray([13, 14]))
	e.submit([["free", 1], ["define", 2]], [[2, Transform3D.IDENTITY]], {"id": "B"})
	e.commands.append(e.record_draw.bind(draws))
	e.drain()
	check(draws.size() == 2 and draws[0].frame.id == "A" and draws[1].frame.id == "B", "Frame B cannot be consumed by draw A")
	check(draws[0].ops == [["layer", 3, PackedByteArray([11, 12])], ["define", 1], ["pose", 1, PackedByteArray([21])]], "Queued A retains its layers, defines and pose after B staging changes")
	check(draws[1].ops == [["layer", 4, PackedByteArray([13, 14])], ["free", 1], ["define", 2]], "Frame B preserves source operation order and texture-before-material semantics")
	check(draws[0].instances[0][0] == 1 and draws[1].instances[0][0] == 2, "Instances stay bound to the corresponding frame packet")
	check(not draws[0].history and draws[1].history, "Only frame B consumes the history reset requested for B")
	e.submit([], [[2, Transform3D.IDENTITY]], {"id": "C"})
	e.commands.append(e.record_draw.bind(draws))
	e.drain()
	check(not draws[2].history, "Consumed main history request does not repeat on unchanged frames")
	e.release()
	e.drain()

func _boundaries() -> void:
	var e := effect()
	var draws := []
	e.queue_layer(2, PackedByteArray([5]))
	e.queue_reset(false)
	check(e.commands.size() == 1 and e._pending_ops.is_empty() and e._ops.is_empty(), "Reset flushes earlier staged texture data without waiting for a replacement frame")
	e.next()
	check(e._ops == [["layer", 2, PackedByteArray([5])], ["reset", false]], "Layer and geometry-reset boundary preserve FIFO order")
	e.record_draw(draws)
	check(not draws[0].history, "Geometry-only boundary does not request history reset")
	e.queue_reset(true)
	e.next()
	e._apply_ops(e._ops)
	e._ops = []
	check(e.history_reset, "Full reset is effective on render before any replacement frame exists")
	e.history_reset = false
	e.submit([], [], {"id": "new-context"})
	e.commands.append(e.record_draw.bind(draws))
	e.drain()
	check(draws[1].history, "First valid replacement frame also resets history after a context boundary")
	e.queue_reset(false)
	e.submit([["define", 9]], [[9, Transform3D.IDENTITY]], {"id": "enabled-again"})
	e.commands.append(e.record_draw.bind(draws))
	e.drain()
	check(draws[2].ops == [["reset", false], ["define", 9]] and draws[2].frame.id == "enabled-again", "Disable/re-enable reset and resend retain their original ordering")
	e.release()
	e.drain()

func _switch_immutable() -> void:
	var e := effect()
	var tracer := Candidate.new()
	tracer._effect = e
	tracer._static_entries = [[101, Transform3D.IDENTITY], [102, Transform3D.IDENTITY]]
	var published: Array = tracer._static_entries
	e.submit([], [], {"id": "old-context", "statics": published})
	var camera := Camera3D.new()
	var world := Node3D.new()
	var sun := DirectionalLight3D.new()
	tracer._switch({"camera": camera, "root": world, "sun": sun, "environment": null, "effects": null, "arena": null})
	check(published.size() == 2 and tracer._static_entries.is_empty(), "Real context switch replaces the published statics array rather than clearing it")
	e.next()
	check(e._frame.statics.size() == 2 and e._frame.statics[0][0] == 101, "Delayed old packet retains immutable static placements across the switch")
	e.drain()
	check(e._ops.any(func(op: Array) -> bool: return op[0] == "reset"), "Actual switch queues its reset even before the next snapshot")
	e.release()
	e.drain()
	tracer.free()
	camera.free()
	world.free()
	sun.free()

func _release() -> void:
	var e := effect()
	e.enabled = true
	e.submit([["define", 4]], [[4, Transform3D.IDENTITY]], {"id": "last"})
	e.queue_layer(7, PackedByteArray([99]))
	e.release()
	check(e._closed and not e.enabled and e._pending_ops.is_empty() and e.commands.size() == 2, "Release disables the compositor and drops unpublished staging before ordered retirement")
	var queued := e.commands.size()
	e.release()
	e.queue_layer(1, PackedByteArray([1]))
	e.queue_reset()
	e.reset_history()
	e.submit([["define", 5]], [], {"id": "too-late"})
	e.prepare_soon()
	e.pump()
	check(e.commands.size() == queued and e._pending_ops.is_empty(), "Repeated release and late main updates cannot queue setup or retain data")
	e.next()
	check(e._frame.id == "last" and e.frees == 0, "An earlier ordered packet may finish before retirement")
	e.next()
	check(e.state() == Candidate.Effect.RELEASED and e.frees == 1, "Retirement frees once and enters terminal RELEASED state")
	check(e._ops.is_empty() and e._frame.is_empty() and e._instances.is_empty() and e._spirv.is_empty(), "Retirement releases queued scene and shader references")
	e._accept_packet([["define", 6]], [], {"id": "late-render"}, true)
	e._accept_ops([["reset", true]])
	e._setup()
	e._render_callback(0, null)
	e._retire()
	check(e.state() == Candidate.Effect.RELEASED and e.frees == 1 and e._ops.is_empty(), "Late render packets, setup and surviving-camera callbacks cannot resurrect resources")
	var tracer := Candidate.new()
	tracer._effect = e
	tracer.set_enabled(true)
	check(not tracer.enabled, "Public enable refuses a terminally released Effect")
	tracer.free()

func _external_owner() -> void:
	ExternalQueue.commands.clear()
	ExternalQueue.events.clear()
	var e := ExternallyQueuedEffect.new()
	e._ready_state = Candidate.Effect.READY
	var lifetime: WeakRef = weakref(e)
	e.submit([], [], {"id": "before-retirement"})
	e.release()
	check(ExternalQueue.commands.size() == 2, "External executor receives preceding work then one terminal retirement")
	e.release()
	e.queue_layer(1, PackedByteArray([1]))
	e.queue_reset()
	e.reset_history()
	e.submit([], [], {"id": "too-late"})
	e.prepare_soon()
	e.pump()
	check(ExternalQueue.commands.size() == 2 and e._pending_ops.is_empty(), "Closing owner cannot publish more work or recreate setup")
	e = null
	var retained := alive(lifetime)
	check(retained and ExternalQueue.commands.all(func(command: Callable) -> bool: return command.is_valid()),
		"Queued retirement retains the last Effect owner and preceding Callables")
	if retained:
		ExternalQueue.next()
		check(alive(lifetime) and ExternalQueue.events == ["before-retirement"],
			"Preceding queued work runs with a live Effect before retirement")
		ExternalQueue.next()
		check(not alive(lifetime) and ExternalQueue.commands.is_empty(),
			"Effect dies after terminal execution and the last bound Callable is dropped")
		check(ExternalQueue.events == ["before-retirement", "retired"], "External queue frees once with no late resurrection")
	# A failed negative control must not invoke its invalid target.
	ExternalQueue.commands.clear()
	ExternalQueue.events.clear()

func _failed() -> void:
	var e := effect()
	e.submit([["define", 8]], [], {"id": "queued-before-failure"})
	e._ready_state = Candidate.Effect.FAILED
	e.next()
	check(e._ops.is_empty() and e._frame.is_empty(), "Already queued packets are discarded if render setup failed before acceptance")
	e.queue_layer(1, PackedByteArray([1]))
	e.queue_reset()
	e.submit([["define", 9]], [], {"id": "after-failure"})
	check(e.commands.is_empty() and e._pending_ops.is_empty(), "Failure still rejects further main-side data")
	e.release()
	e.drain()
	check(e.state() == Candidate.Effect.RELEASED, "Failure cleanup can retire terminally without retrying setup")
