class_name ELPathTracingSupport
extends RefCounted
## The game's only way to the path tracer (ELPathTracing). From Godot 4.8 the
## browser's engine has no RenderingDevice class at all: a script that names
## it does not compile there, nor does any script that names such a script.
## So the tracer is loaded by its path, and only where the engine has it.

const TRACER := "res://src/render/path_tracing.gd"

## The size of the sun's disc, by its distance: the traced and the ordinary
## shadows soften alike.
const SUN_RADIUS := 0.02

## The tracer's script, or null where the engine cannot compile it.
static func script() -> GDScript:
	return load(TRACER) as GDScript if ClassDB.class_exists(&"RenderingDevice") else null

## Whether this run can trace (ELPathTracing.available).
static func available() -> bool:
	var tracer := script()
	return tracer != null and bool(tracer.call(&"available"))

## A tracer for the game, or null.
static func create() -> Node:
	var tracer := script()
	return tracer.new() as Node if tracer != null else null
