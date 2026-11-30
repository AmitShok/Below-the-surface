extends Node
## Screenshot harness (needs a window, not --headless):
##   godot --path . res://tests/shot.tscn -- scenario=combat floor=1 out=C:/tmp/x.png
## Starts a run, stages a scenario, waits, saves the frame and quits.

var args := {}


func _ready() -> void:
	Profile.use_test_profile()
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	var keeper := Node.new()
	keeper.set_script(load("res://tests/shot_keeper.gd"))
	keeper.set(&"args", args)
	get_tree().root.add_child.call_deferred(keeper)
	queue_free()
