extends Node
## Entry scene for the animation contact sheet (anim_keeper.gd).

func _ready() -> void:
	Profile.use_test_profile()
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	var keeper := Node.new()
	keeper.set_script(load("res://tests/anim_keeper.gd"))
	keeper.set(&"args", args)
	get_tree().root.add_child.call_deferred(keeper)
	queue_free()
