# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The simulation uses plain classes only, on one thread, with no clock, no
## files and no unseeded random numbers (ARCHITECTURE 2).

const ROOTS: PackedStringArray = ["res://src/sim", "res://src/defs"]
## The one folder that may read definition files.
const LOADERS: String = "res://src/defs/loaders"
## Words that may not appear in code. Comments are skipped.
const FORBIDDEN: PackedStringArray = [
	"Node", "Node2D", "Node3D", "SceneTree", "Input", "InputEvent", "Time", "OS", "Engine",
	"RenderingServer", "MeshInstance3D", "Camera3D", "Control", "Thread", "WorkerThreadPool",
	"Mutex", "Semaphore", "ProjectSettings", "DisplayServer",
]
const FILE_WORDS: PackedStringArray = ["FileAccess", "DirAccess"]
## Global random functions. A method on a seeded generator is fine.
const RANDOM: String = "(?<![\\w.])(randf|randi|randfn|randf_range|randi_range|randomize|rand_from_seed)\\s*\\(|\\.(shuffle|pick_random)\\s*\\("
## Views and tools sit above the simulation, so it may not name them.
const HIGHER: PackedStringArray = ["ParkView", "CameraRig", "ToolHost", "TrackTool", "AudioDirector", "SaveStore", "SimRunner"]


func test_simulation_is_pure() -> void:
	var words: RegEx = RegEx.create_from_string("\\b(" + "|".join(FORBIDDEN + HIGHER) + ")\\b")
	var files_words: RegEx = RegEx.create_from_string("\\b(" + "|".join(FILE_WORDS) + ")\\b")
	var random: RegEx = RegEx.create_from_string(RANDOM)
	var files: PackedStringArray = PackedStringArray()
	for root: String in ROOTS:
		_collect(root, files)
	assert_true(files.size() > 10, "the simulation files were scanned")
	for path: String in files:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var code: String = _code_of(lines[i])
			var found: RegExMatch = words.search(code)
			if found == null:
				found = random.search(code)
			if found == null and not path.begins_with(LOADERS):
				found = files_words.search(code)
			if found != null:
				fail("%s:%d uses %s" % [path, i + 1, found.get_string()])


## The line without its comment and without text in quotes.
func _code_of(line: String) -> String:
	var out: String = RegEx.create_from_string("\"[^\"]*\"").sub(line, "\"\"", true)
	var mark: int = out.find("#")
	return out if mark < 0 else out.left(mark)


func _collect(dir_path: String, out: PackedStringArray) -> void:
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub_dir), out)
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == "gd":
			out.append(dir_path.path_join(file_name))
