# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every way out of the app from src/ui waits for a park that is still being
## written (Lazy.finish_saves) before it quits.


func test_every_quit_in_the_screens_is_right_after_finish_saves() -> void:
	var seen: int = 0
	for file_name: String in DirAccess.get_files_at("res://src/ui"):
		if not file_name.ends_with(".gd"):
			continue
		var text: String = FileAccess.get_file_as_string("res://src/ui/" + file_name)
		var lines: PackedStringArray = text.split("\n")
		for i: int in lines.size():
			if not lines[i].contains(".quit("):
				continue
			seen += 1
			var before: String = ""
			var at: int = i - 1
			while at >= 0 and (lines[at].strip_edges().is_empty() or lines[at].strip_edges().begins_with("#")):
				at -= 1
			if at >= 0:
				before = lines[at].strip_edges()
			assert_eq(before, "Lazy.finish_saves()", "%s line %d" % [file_name, i + 1])
	assert_true(seen >= 1, "the app shell has its quit")
