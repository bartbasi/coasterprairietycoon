# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Project wide rules from CLAUDE.md: the source file header, the license
## files, and the names that must never appear in the repo.

const HEADER_LINE_2: String = "# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE."
const GPL_MD5: String = "1ebbd3e34237af26da5dc08a4e440464"
const SOURCE_EXTENSIONS: PackedStringArray = ["gd", "gdshader"]
## Folders at the repo root that hold no source of ours. Matched at the root
## only, so a folder with one of these names deeper in the tree is still checked.
const SKIPPED_ROOT_DIRS: PackedStringArray = [".godot", ".git", ".claude", "android", "build", "docs"]
## The name check also reads docs/ and .claude/.
const NAME_SKIPPED_ROOT_DIRS: PackedStringArray = [".godot", ".git", "android", "build"]
## Files checked for another game's name.
const NAME_CHECKED: PackedStringArray = ["gd", "gdshader", "tscn", "tres", "json", "cfg", "godot", "md", "txt", "sh", "ps1"]
## The two places the series is named: the owner's kickoff text, word for word,
## and the copy of it dropped in the folder, which git ignores. Neither is in
## the public repo.
const NAME_EXEMPT: PackedStringArray = ["res://docs/BRIEF.md", "res://COASTER_KICKOFF_PROMPT.md"]
## This folder spells the forbidden names on purpose.
const OWN_DIR: String = "res://tests/project"


func test_every_source_file_starts_with_the_header() -> void:
	var header_line_1: String = "# %s. %s" % [AppInfo.name(), AppInfo.COPYRIGHT]
	var files: PackedStringArray = PackedStringArray()
	_collect("res://", SOURCE_EXTENSIONS, SKIPPED_ROOT_DIRS, files)
	assert_true(files.size() > 0, "found no source files")
	for path: String in files:
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		# A shader comment starts with "//" where a script comment starts with "#".
		var mark: String = "//" if path.get_extension() == "gdshader" else "#"
		var want_1: String = mark + header_line_1.trim_prefix("#")
		var want_2: String = mark + HEADER_LINE_2.trim_prefix("#")
		var ok: bool = lines.size() >= 2 and lines[0].strip_edges() == want_1 and lines[1].strip_edges() == want_2
		assert_true(ok, "%s does not start with the two line header" % path)


func test_license_is_the_official_gpl_text() -> void:
	assert_eq(FileAccess.get_md5("res://LICENSE"), GPL_MD5)


func test_notice_has_the_copyright_line_and_attribution() -> void:
	var notice: String = FileAccess.get_file_as_string("res://NOTICE")
	assert_true(notice.contains(AppInfo.COPYRIGHT), "copyright line")
	assert_true(notice.contains(AppInfo.CREDIT), "credit")
	assert_true(notice.begins_with(AppInfo.name() + "\n"), "NOTICE starts with the game's name")


func test_no_other_games_name_in_the_repo() -> void:
	# Brief section 4. Matched without regard to case, with or without spaces,
	# hyphens or underscores between the words.
	var gap: String = "[\\s_-]*"
	var pattern: String = "(?i)(roller" + gap + "coaster" + gap + "tycoon|\\bRCT\\d?\\b|open" + gap + "rct|parkitect|planet" + gap + "coaster|thrillville)"
	var regex: RegEx = RegEx.create_from_string(pattern)
	var files: PackedStringArray = PackedStringArray()
	_collect("res://", NAME_CHECKED, NAME_SKIPPED_ROOT_DIRS, files)
	assert_true(files.size() > 20, "the docs and agent files were scanned too")
	for path: String in files:
		if NAME_EXEMPT.has(path) or path.begins_with(OWN_DIR + "/"):
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var found: RegExMatch = regex.search(lines[i])
			if found != null:
				fail("%s:%d names another game: %s" % [path, i + 1, found.get_string(1)])


func test_the_name_check_catches_run_together_spellings() -> void:
	var gap: String = "[\\s_-]*"
	var regex: RegEx = RegEx.create_from_string("(?i)(roller" + gap + "coaster" + gap + "tycoon)")
	assert_not_null(regex.search("a RollerCoasterTycoon clone"))
	assert_not_null(regex.search("roller coaster  tycoon"))
	assert_not_null(regex.search("roller_coaster-tycoon"))
	assert_null(regex.search("a roller coaster and a tycoon"))


func _collect(dir_path: String, extensions: PackedStringArray, skipped_root_dirs: PackedStringArray, out: PackedStringArray) -> void:
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		if dir_path == "res://" and skipped_root_dirs.has(sub_dir):
			continue
		_collect(dir_path.path_join(sub_dir), extensions, skipped_root_dirs, out)
	for file_name: String in DirAccess.get_files_at(dir_path):
		if extensions.has(file_name.get_extension()):
			out.append(dir_path.path_join(file_name))
