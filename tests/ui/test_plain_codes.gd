# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every code a check can give back reads as a plain sentence, so the player
## never sees "Exit cut off." The codes are collected from the source text
## (the failure("...") calls in src/ and the codes the *_problem functions
## return), not listed by hand, so a new code that has no words fails here.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")


## Every .gd file under dir.
func _files(dir: String, out: PackedStringArray) -> void:
	for name_text: String in DirAccess.get_files_at(dir):
		if name_text.ends_with(".gd"):
			out.append(dir.path_join(name_text))
	for sub: String in DirAccess.get_directories_at(dir):
		_files(dir.path_join(sub), out)


func _read(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


## Codes of CommandResult.failure("code") in the simulation.
func _failure_codes() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var regex: RegEx = RegEx.new()
	regex.compile("CommandResult\\.failure\\(\"([a-z][a-z_0-9]*)\"")
	var files: PackedStringArray = PackedStringArray()
	_files("res://src/sim", files)
	for path: String in files:
		for found: RegExMatch in regex.search_all(_read(path)):
			var code: String = found.get_string(1)
			if not out.has(code):
				out.append(code)
	out.sort()
	return out


## Codes the functions named *_problem give back as text.
func _problem_codes() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var head: RegEx = RegEx.new()
	head.compile("(?m)^func [a-z_]*problem[a-z_]*\\(")
	var literal: RegEx = RegEx.new()
	literal.compile("return \"([a-z][a-z_0-9]*)\"|\"problem\": \"([a-z][a-z_0-9]*)\"|\"error\": \"([a-z][a-z_0-9]*)\"")
	var files: PackedStringArray = PackedStringArray()
	_files("res://src/sim", files)
	for path: String in files:
		var text: String = _read(path)
		for start: RegExMatch in head.search_all(text):
			var body_start: int = start.get_end()
			var next: int = text.find("\nfunc ", body_start)
			var body: String = text.substr(body_start, (next if next >= 0 else text.length()) - body_start)
			for found: RegExMatch in literal.search_all(body):
				var code: String = found.get_string(1)
				if code.is_empty():
					code = found.get_string(2) if not found.get_string(2).is_empty() else found.get_string(3)
				if not out.has(code):
					out.append(code)
	out.sort()
	return out


## True when text is what UiText.problem makes of a code it does not know.
func _is_raw(code: String, text: String) -> bool:
	return text == code.replace("_", " ").capitalize() + "."


func test_the_source_gives_a_real_list_of_codes() -> void:
	assert_true(_failure_codes().size() > 30, "failure codes found: %d" % _failure_codes().size())
	assert_true(_problem_codes().size() > 10, "problem codes found: %d" % _problem_codes().size())


func test_every_failure_code_has_a_plain_sentence() -> void:
	var p: Park = Fakes.park()
	var raw: PackedStringArray = PackedStringArray()
	var generic: PackedStringArray = PackedStringArray()
	for code: String in _failure_codes():
		var text: String = UiText.result(p, CommandResult.failure(code))
		if text.is_empty() or _is_raw(code, text):
			raw.append(code)
		elif text == UiText.GENERIC_REFUSAL:
			generic.append(code)
	assert_true(raw.is_empty(), "codes shown as raw words: %s" % ", ".join(raw))
	assert_true(generic.is_empty(), "codes with only the generic sentence: %s" % ", ".join(generic))


func test_every_problem_code_has_a_plain_sentence() -> void:
	var p: Park = Fakes.park()
	var raw: PackedStringArray = PackedStringArray()
	for code: String in _problem_codes():
		var text: String = UiText.problem(code)
		# A code the tools give with details is worded by ToolText.
		var told: String = UiText.result(p, CommandResult.failure(code))
		if (text.is_empty() or _is_raw(code, text)) and (told.is_empty() or told == UiText.GENERIC_REFUSAL or _is_raw(code, told)):
			raw.append(code)
	assert_true(raw.is_empty(), "problem codes shown as raw words: %s" % ", ".join(raw))
