extends Node
## Entry scene for the two-process online test (net_keeper.gd does the work
## and survives scene changes on the root).

func _ready() -> void:
	Profile.use_test_profile()
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	var keeper := Node.new()
	keeper.set_script(load("res://tests/net_keeper.gd"))
	keeper.set(&"args", args)
	get_tree().root.add_child.call_deferred(keeper)
	queue_free()
