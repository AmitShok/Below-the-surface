extends Node
## Entry scene for the combo mechanics test (combo_keeper.gd survives scene changes).

func _ready() -> void:
	Profile.use_test_profile()
	var keeper := Node.new()
	keeper.set_script(load("res://tests/combo_keeper.gd"))
	get_tree().root.add_child.call_deferred(keeper)
	queue_free()
