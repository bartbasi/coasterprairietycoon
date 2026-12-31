# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## No code, id or event kind reaches the player. Every refusal code the
## simulation can give has a sentence, every breakdown, staff job and guest
## thought reads as words, and a few screens are checked for raw ids.

var park: Park


func before_each() -> void:
	park = Park.new(DefLoader.new().load_all(), 12345)


## Every .gd file under a folder, recursively.
func _files(dir: String, out: Array[String]) -> void:
	for name_text: String in DirAccess.get_directories_at(dir):
		_files(dir + "/" + name_text, out)
	for file_name: String in DirAccess.get_files_at(dir):
		if file_name.ends_with(".gd"):
			out.append(dir + "/" + file_name)


func _text_of(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	return file.get_as_text() if file != null else ""


## The codes a command can be refused with: the string given to
## CommandResult.failure() anywhere in src/sim, and what open_problem returns.
func _refusal_codes() -> PackedStringArray:
	var found: Dictionary[String, bool] = {}
	var files: Array[String] = []
	_files("res://src/sim", files)
	var regex: RegEx = RegEx.new()
	regex.compile("failure\\(\"([a-z_0-9]+)\"")
	for path: String in files:
		var source: String = _text_of(path)
		for m: RegExMatch in regex.search_all(source):
			found[m.get_string(1)] = true
	var store: String = _text_of("res://src/sim/rides/ride_store.gd")
	var start: int = store.find("func open_problem")
	var end: int = store.find("\nfunc ", start + 10)
	var returns: RegEx = RegEx.new()
	returns.compile("return \"([a-z_0-9]+)\"")
	for m2: RegExMatch in returns.search_all(store.substr(start, end - start)):
		found[m2.get_string(1)] = true
	var out: PackedStringArray = PackedStringArray()
	for code: String in found:
		out.append(code)
	out.sort()
	return out


func test_the_scan_finds_codes() -> void:
	var codes: PackedStringArray = _refusal_codes()
	assert_true(codes.size() > 20, "found %d codes" % codes.size())
	assert_true(codes.has("no_cash"))
	assert_true(codes.has("price_fixed"))


func test_every_refusal_code_has_a_sentence() -> void:
	for code: String in _refusal_codes():
		var sentence: String = UiText.result(park, CommandResult.failure(code))
		assert_ne(sentence, "", "%s has no sentence" % code)
		assert_ne(sentence, UiText.GENERIC_REFUSAL, "%s only gets the generic line" % code)
		assert_false(sentence.contains("_"), "%s shows a raw code: %s" % [code, sentence])
		assert_false(sentence == code, "%s is shown as itself" % code)


func test_every_breakdown_reads_as_words() -> void:
	for id: String in RideStore.BREAKDOWNS:
		var words: String = UiText.breakdown_word(id)
		assert_ne(words, "Something broke.", "%s has no sentence" % id)
		assert_false(words.begins_with("B"), "%s shows its id" % id)
	assert_eq(UiText.breakdown_word("B99"), "Something broke.")


func test_every_staff_job_has_words() -> void:
	var files: Array[String] = []
	_files("res://src/sim/staff", files)
	var regex: RegEx = RegEx.new()
	regex.compile("\\.job = (?:\"([a-z_]+)\")")
	var regex2: RegEx = RegEx.new()
	regex2.compile("\"([a-z_]+)\"")
	var jobs: Dictionary[String, bool] = {}
	for path: String in files:
		var source: String = _text_of(path)
		for m: RegExMatch in regex.search_all(source):
			jobs[m.get_string(1)] = true
	# The sweep and bin jobs are chosen in one line, so name them here too.
	jobs["sweep"] = true
	jobs["empty_bin"] = true
	for job: String in jobs:
		var member: StaffMember = StaffMember.new()
		member.state = StaffMember.State.WORKING
		member.job = job
		assert_ne(UiStaffPanel.job_text(member), "Working", "%s has no sentence" % job)


func test_every_guest_thought_reads_as_words() -> void:
	for id: Variant in Thoughts.TABLE:
		var line: String = Thoughts.text(park, str(id), 0)
		assert_ne(line, "", "%s has no text" % str(id))
		assert_false(line.contains("_"), "%s shows a raw id: %s" % [str(id), line])


func test_ride_and_staff_state_words_are_not_ids() -> void:
	for state: int in [Ride.State.BUILDING, Ride.State.CLOSED, Ride.State.TESTING, Ride.State.OPEN, Ride.State.BROKEN, Ride.State.CRASHED]:
		var word: String = UiText.state_word(state)
		assert_ne(word, "")
		assert_false(word.contains("_"))
