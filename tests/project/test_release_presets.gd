# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The two release presets are the debug Android preset except for the output file and the
## Gradle switches. Only the bundle uses Gradle, all three build arm64-v8a only, and the
## package and version are the same in all three. Read as plain text, never through a loader
## that makes objects. scripts/check_release.sh makes the same checks on the real files.

const PRESETS_PATH: String = "res://export_presets.cfg"
const DEBUG_NAME: String = "Android"
const APK_NAME: String = "Android release APK"
const AAB_NAME: String = "Android release AAB"
## The keys that may differ between the three presets.
const MAY_DIFFER: PackedStringArray = [
	"name", "runnable", "export_path", "gradle_build/use_gradle_build", "gradle_build/export_format", "gradle_build/target_sdk",
]


func test_the_three_android_presets_exist() -> void:
	var presets: Dictionary[String, Dictionary] = _read()
	for preset_name: String in [DEBUG_NAME, APK_NAME, AAB_NAME]:
		assert_true(presets.has(preset_name), "preset '%s' is there" % preset_name)


func test_package_and_version_agree() -> void:
	var presets: Dictionary[String, Dictionary] = _read()
	for key: String in ["package/unique_name", "version/code", "version/name"]:
		var want: String = _opt(presets, DEBUG_NAME, key)
		assert_false(want.is_empty(), "%s is set" % key)
		assert_eq(_opt(presets, APK_NAME, key), want, "%s in the APK preset" % key)
		assert_eq(_opt(presets, AAB_NAME, key), want, "%s in the AAB preset" % key)
	var code: String = _opt(presets, DEBUG_NAME, "version/code")
	assert_true(code.is_valid_int() and int(code) >= 1, "the version code is a whole number from 1")


func test_only_the_bundle_uses_gradle() -> void:
	var presets: Dictionary[String, Dictionary] = _read()
	assert_eq(_opt(presets, DEBUG_NAME, "gradle_build/use_gradle_build"), "false")
	assert_eq(_opt(presets, APK_NAME, "gradle_build/use_gradle_build"), "false")
	assert_eq(_opt(presets, AAB_NAME, "gradle_build/use_gradle_build"), "true")
	assert_eq(_opt(presets, AAB_NAME, "gradle_build/export_format"), "1", "the bundle format")
	assert_eq(_opt(presets, APK_NAME, "gradle_build/export_format"), "0", "the APK format")
	assert_eq(_opt(presets, AAB_NAME, "gradle_build/target_sdk"), "36", "Google Play's target SDK")


func test_arm64_only() -> void:
	var presets: Dictionary[String, Dictionary] = _read()
	for preset_name: String in [DEBUG_NAME, APK_NAME, AAB_NAME]:
		assert_eq(_opt(presets, preset_name, "architectures/arm64-v8a"), "true", "%s builds arm64" % preset_name)
		for other: String in ["architectures/armeabi-v7a", "architectures/x86", "architectures/x86_64"]:
			assert_eq(_opt(presets, preset_name, other), "false", "%s: %s is off" % [preset_name, other])


func test_release_presets_are_the_debug_preset() -> void:
	var presets: Dictionary[String, Dictionary] = _read()
	var debug: Dictionary = presets.get(DEBUG_NAME, {})
	for preset_name: String in [APK_NAME, AAB_NAME]:
		var other: Dictionary = presets.get(preset_name, {})
		assert_eq(other.size(), debug.size(), "%s has the same number of settings" % preset_name)
		for key: String in debug.keys():
			if MAY_DIFFER.has(key):
				continue
			assert_eq(other.get(key, "<missing>"), debug[key], "%s: %s is as in the debug preset" % [preset_name, key])


func test_release_outputs_go_to_build() -> void:
	var presets: Dictionary[String, Dictionary] = _read()
	assert_true(_opt(presets, APK_NAME, "export_path").ends_with(".apk"), "the APK preset writes an .apk")
	assert_true(_opt(presets, AAB_NAME, "export_path").ends_with(".aab"), "the AAB preset writes an .aab")
	for preset_name: String in [APK_NAME, AAB_NAME]:
		assert_true(_opt(presets, preset_name, "export_path").begins_with("build/"), "%s writes under build/" % preset_name)


## Every preset, by name: its settings, from both the preset block and the options block.
## Keys of the preset block (export_path, runnable, the filters) are kept under their own names.
func _read() -> Dictionary[String, Dictionary]:
	var text: String = FileAccess.get_file_as_string(PRESETS_PATH)
	assert_true(text.length() > 0, "export_presets.cfg is there")
	var by_index: Dictionary[String, Dictionary] = {}
	var names: Dictionary[String, String] = {}
	var index: String = ""
	for raw: String in text.replace("\r", "").split("\n"):
		var line: String = raw.strip_edges()
		if line.begins_with("[preset."):
			index = line.trim_prefix("[preset.").trim_suffix("]").trim_suffix(".options")
			if not by_index.has(index):
				by_index[index] = {}
			continue
		if index.is_empty() or line.is_empty() or not line.contains("="):
			continue
		var cut: int = line.find("=")
		var key: String = line.substr(0, cut)
		var value: String = line.substr(cut + 1).trim_prefix("\"").trim_suffix("\"")
		if key == "name":
			names[value] = index
		by_index[index][key] = value
	var result: Dictionary[String, Dictionary] = {}
	for preset_name: String in names.keys():
		result[preset_name] = by_index[names[preset_name]]
	return result


func _opt(presets: Dictionary[String, Dictionary], preset_name: String, key: String) -> String:
	var preset: Dictionary = presets.get(preset_name, {})
	return str(preset.get(key, ""))
