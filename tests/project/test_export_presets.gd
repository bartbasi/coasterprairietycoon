# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## export_presets.cfg keeps the dev folders out of every export, asks for no
## Android permission, keeps backup off, and holds no account path or password.
## Read as plain text, never through a loader that makes objects.

const PRESETS_PATH: String = "res://export_presets.cfg"
const LEFT_OUT: PackedStringArray = ["tools/*", "tests/*", "docs/*", "prototypes/*", "scripts/*"]
const KEPT_IN: PackedStringArray = ["LICENSE", "NOTICE", "OFL.txt", "data/"]


func test_every_preset_filters_its_files() -> void:
	var presets: int = 0
	var excludes: int = 0
	var includes: int = 0
	for line: String in _lines():
		if line.begins_with("name="):
			presets += 1
		if line.begins_with("exclude_filter="):
			excludes += 1
			for pattern: String in LEFT_OUT:
				assert_true(line.contains(pattern), "exclude_filter lacks %s" % pattern)
		if line.begins_with("include_filter="):
			includes += 1
			for part: String in KEPT_IN:
				assert_true(line.contains(part), "include_filter lacks %s" % part)
	assert_true(presets >= 2, "an Android and a Windows preset")
	assert_eq(excludes, presets, "every preset has an exclude_filter")
	assert_eq(includes, presets, "every preset has an include_filter")


func test_no_android_permission_is_on() -> void:
	var seen: int = 0
	for line: String in _lines():
		if not line.begins_with("permissions/"):
			continue
		seen += 1
		if line.begins_with("permissions/custom_permissions="):
			assert_eq(line, "permissions/custom_permissions=PackedStringArray()")
		else:
			assert_true(line.ends_with("=false"), "permission is on: %s" % line)
	assert_true(seen > 100, "the Android permission list is there")


func test_backup_is_off() -> void:
	assert_true(_lines().has("user_data_backup/allow=false"))


func test_no_account_path_and_no_signing_detail() -> void:
	for line: String in _lines():
		var lower: String = line.to_lower().replace("\\", "/")
		assert_false(lower.contains("/users/") or lower.contains("appdata"), "user path: %s" % line)
		assert_false(lower.contains("password") or lower.contains("keystore"), "signing detail: %s" % line)
		if line.begins_with("export_path="):
			assert_true(line.begins_with("export_path=\"build/"), "export_path is under build/")


func _lines() -> PackedStringArray:
	var text: String = FileAccess.get_file_as_string(PRESETS_PATH)
	assert_true(text.length() > 0, "export_presets.cfg is there")
	return text.replace("\r", "").split("\n")
