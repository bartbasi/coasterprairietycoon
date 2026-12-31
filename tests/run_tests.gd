# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Headless test runner. No addons.
##
## Run from the repo root:
##     godot --headless --path . --script res://tests/run_tests.gd
##
## Finds every tests/**/test_*.gd file, runs each method whose name starts
## with "test_" on a fresh instance, and prints a summary. Exits with code 0
## when every test passes and 1 otherwise. A script error raised while a test
## runs (a null access, for example) counts as a failure for that test.
## `-- --only=<areas>` and `-- --files=<test files>` pick what runs. `--tally`
## prints "END <file> <tests> <failed>" after each file, for scripts/batch.js.

const TESTS_ROOT: String = "res://tests"
const BaseTest: GDScript = preload("res://tests/base_test.gd")


## Collects script errors raised while a test runs. Godot can log from any
## thread, so access goes through a mutex.
class ErrorCatcher extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _errors: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_SCRIPT:
			return
		var text: String = rationale if not rationale.is_empty() else code
		_mutex.lock()
		_errors.append("script error in %s() at %s:%d: %s" % [function, file, line, text])
		_mutex.unlock()

	## Returns the errors logged since the last call and clears the list.
	func take() -> PackedStringArray:
		_mutex.lock()
		var result: PackedStringArray = _errors
		_errors = PackedStringArray()
		_mutex.unlock()
		return result


var _catcher: ErrorCatcher = ErrorCatcher.new()
## Addresses a test tried to open with no recorder of its own. Every test starts
## with this guard as the opener, so nothing real ever opens.
var _stray_opens: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	OS.add_logger(_catcher)
	# Several runs often go at once on this machine. Each has its own folder.
	var folder: String = "run_%d" % OS.get_process_id()
	_fresh_folder()
	var exit_code: int = _run_all()
	# As the app does before it quits: no loader thread is left running.
	Lazy.finish()
	_remove_tree(SaveStore.DEV_DIR.path_join(folder))
	OS.remove_logger(_catcher)
	quit(exit_code)


## Empties this run's own folder. Every test file starts with it empty, so a
## park one file left behind never changes what the next one finds.
func _fresh_folder() -> void:
	var folder: String = "run_%d" % OS.get_process_id()
	# A save still on its way is waited for first (use_dev_folder settles).
	SaveStore.use_dev_folder(folder)
	_remove_tree(SaveStore.DEV_DIR.path_join(folder))
	DirAccess.make_dir_recursive_absolute(SaveStore.DEV_DIR.path_join(folder))


## Removes this run's own folder and what is in it.
func _remove_tree(path: String) -> void:
	if not path.get_file().begins_with("run_") and not path.contains("/run_"):
		return
	if not DirAccess.dir_exists_absolute(path):
		return
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for dir: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(dir))
	DirAccess.remove_absolute(path)


func _run_all() -> int:
	print("%s tests, Godot %s" % [AppInfo.name(), Engine.get_version_info().string])
	var files: PackedStringArray = PackedStringArray()
	_collect_test_files(TESTS_ROOT, files)
	files.sort()
	# `-- --only=sim,run` runs only those areas (folders under tests/).
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			var areas: PackedStringArray = argument.trim_prefix("--only=").split(",", false)
			var kept: PackedStringArray = PackedStringArray()
			for path: String in files:
				for area: String in areas:
					if path.begins_with(TESTS_ROOT.path_join(area) + "/"):
						kept.append(path)
						break
			files = kept
			if files.is_empty():
				print("No test file matches %s." % argument)
				return 1
	# `-- --files=res://tests/sim/test_a.gd,res://tests/ui/test_b.gd` runs only those
	# files (scripts/test_all.sh splits the run this way). Each name must be a test
	# file that exists. A name that matches nothing fails the run.
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--files="):
			var wanted: PackedStringArray = argument.trim_prefix("--files=").split(",", false)
			var kept_files: PackedStringArray = PackedStringArray()
			var unknown: bool = wanted.is_empty()
			for name: String in wanted:
				var full: String = name if name.begins_with("res://") else "res://".path_join(name)
				if files.has(full):
					if not kept_files.has(full):
						kept_files.append(full)
				else:
					print("No test file matches %s." % name)
					unknown = true
			if unknown:
				if wanted.is_empty():
					print("No test file matches %s." % argument)
				return 1
			files = kept_files
	var total: int = 0
	var failed: int = 0
	var tally: bool = OS.get_cmdline_user_args().has("--tally")
	for path: String in files:
		_fresh_folder()
		var result: Vector2i = _run_file(path)
		if tally:
			print("END %s %d %d" % [path, result.x, result.y])
		total += result.x
		failed += result.y
	print("Ran %d tests in %d files: %d passed, %d failed." % [total, files.size(), total - failed, failed])
	return 1 if failed > 0 else 0


func _collect_test_files(dir_path: String, out: PackedStringArray) -> void:
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		_collect_test_files(dir_path.path_join(sub_dir), out)
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			out.append(dir_path.path_join(file_name))


## Runs every test method in one file. Returns (tests run, tests failed).
func _run_file(path: String) -> Vector2i:
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_print_failure(path, "(load)", PackedStringArray(["could not load the script; see the parse error above"]))
		return Vector2i(1, 1)
	var probe: Variant = script.new()
	if not (probe is BaseTest):
		_print_failure(path, "(load)", PackedStringArray(["test files must extend res://tests/base_test.gd"]))
		return Vector2i(1, 1)
	var names: PackedStringArray = _test_method_names(script)
	var failed: int = 0
	for method_name: String in names:
		var problems: PackedStringArray = _run_test(script, method_name)
		if not problems.is_empty():
			failed += 1
			_print_failure(path, method_name, problems)
	print("%s %s (%d tests)" % ["ok  " if failed == 0 else "FAIL", path, names.size()])
	return Vector2i(names.size(), failed)


func _test_method_names(script: GDScript) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and not names.has(method_name):
			names.append(method_name)
	return names


func _run_test(script: GDScript, method_name: String) -> PackedStringArray:
	var test: BaseTest = script.new()
	_catcher.take()
	_stray_opens.clear()
	Links.opener = _guard_open
	test.before_each()
	test.call(method_name)
	test.after_each()
	Links.opener = Callable()
	var problems: PackedStringArray = test.failures.duplicate()
	problems.append_array(_catcher.take())
	for url: String in _stray_opens:
		problems.append("opened %s with no recorder of its own" % url)
	return problems


func _guard_open(url: String) -> void:
	_stray_opens.append(url)


func _print_failure(path: String, method_name: String, problems: PackedStringArray) -> void:
	print("FAIL %s :: %s" % [path, method_name])
	for problem: String in problems:
		print("       %s" % problem)
