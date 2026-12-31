extends SceneTree
## Replays queued spell regressions, then all three Bee Hive battles
## in chapter three of the Vital campaign. Use --queue-only to stop early.
##   godot --headless --path game --script ../tools/bee_hive_playback_check.gd -- --profile=el2
## Takes the installed Etherlords II files, or --el2-path=<folder>.
## For a mobile test build copy bee_hive_playback.gd into the project
## and attach it to an empty Node in the main scene.

func _initialize() -> void:
	root.add_child.call_deferred(preload("bee_hive_playback.gd").new())
