# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/run_tests.gd"
## Runs one test file, or one test in it, for quick checks while working:
##     godot --headless --path . --script res://tests/tools/run_one.gd -- --file=res://tests/tools/test_path_tool.gd
## Add --test=<method name> to run that test alone.


func _run_all() -> int:
	var path: String = ""
	var only: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--file="):
			path = argument.trim_prefix("--file=")
		elif argument.begins_with("--test="):
			only = argument.trim_prefix("--test=")
	if path.is_empty():
		print("Give --file=res://tests/<area>/test_<name>.gd")
		return 1
	if only.is_empty():
		var result: Vector2i = _run_file(path)
		print("Ran %d tests: %d failed." % [result.x, result.y])
		return 1 if result.y > 0 else 0
	var script: GDScript = load(path) as GDScript
	if script == null or not _test_method_names(script).has(only):
		print("No test %s in %s" % [only, path])
		return 1
	var problems: PackedStringArray = _run_test(script, only)
	if not problems.is_empty():
		_print_failure(path, only, problems)
	print("Ran 1 tests: %d failed." % (0 if problems.is_empty() else 1))
	return 0 if problems.is_empty() else 1
