extends Node
## Entry scene for the couch co-op test (couch_keeper.gd survives scene changes).

func _ready() -> void:
	Profile.use_test_profile()
	var keeper := Node.new()
	keeper.set_script(load("res://tests/couch_keeper.gd"))
	get_tree().root.add_child.call_deferred(keeper)
	queue_free()
