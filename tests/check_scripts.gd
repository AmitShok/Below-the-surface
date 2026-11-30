extends Node
## Loads every script in the project so parse/compile errors show up.
## Runs as a scene so autoloads exist:
##   godot --headless --path . res://tests/check_scripts.tscn
func _ready() -> void:
	Profile.use_test_profile()
	var failed := 0
	var count := 0
	for path in _scripts("res://scripts"):
		count += 1
		var script := load(path) as Script
		if script == null or not script.can_instantiate():
			print("FAILED: ", path)
			failed += 1
	print("checked %d scripts, failures: %d" % [count, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			out.append(dir + "/" + file)
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + sub))
	return out
