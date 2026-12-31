# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Does the sound family of a new ride match how it moves? The parts of each model are listed in
## src/models/rides/new_<model>.gd with their movement word (spin, swing, bob, slide, lift, drop, launch, tilt).
## This counts the words in each file. A family that needs a movement the ride does not have fails. A ride
## whose main movement points to another family is printed, for a person to look at.

const MOVES: PackedStringArray = ["spin", "swing", "bob", "slide", "lift", "drop", "launch", "tilt"]
const RIDE_DIR: String = "res://data/rides"


func _count_moves(text: String) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for move: String in MOVES:
		out[move] = text.count(", \"%s\", " % move)
	return out


func _family_of(id: String, params: Dictionary) -> String:
	var own: String = String(params.get("sound", ""))
	if RideFamilies.STREAMS.has(own):
		return own
	return String(RideFamilies.FOR_ID.get(id, ""))


func test_each_new_ride_moves_the_way_its_family_says() -> void:
	var hard: PackedStringArray = PackedStringArray()
	var look: PackedStringArray = PackedStringArray()
	var checked: int = 0
	for file: String in DirAccess.get_files_at(RIDE_DIR):
		if not file.ends_with(".json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RIDE_DIR.path_join(file)))
		if not (parsed is Dictionary):
			continue
		var data: Dictionary = parsed
		if String(data.get("kind", "")) != "flat":
			continue
		var id: String = String(data.get("id", ""))
		var family: String = _family_of(id, data.get("model_params", {}) as Dictionary)
		if family == "" or not RideFamilies.FOR_ID.has(id):
			continue
		var path: String = "res://src/models/rides/new_%s.gd" % String(data.get("model", id))
		if not FileAccess.file_exists(path):
			continue
		var moves: Dictionary[String, int] = _count_moves(FileAccess.get_file_as_string(path))
		checked += 1
		var main: String = ""
		var best: int = 0
		for move: String in MOVES:
			if moves[move] > best:
				best = moves[move]
				main = move
		var summary: String = "%s: family %s, moves %s" % [id, family, str(moves)]
		match family:
			"tower":
				if moves["drop"] + moves["lift"] == 0:
					hard.append(summary + " (a tower family needs a lift or a drop)")
			"launch":
				if moves["launch"] + moves["drop"] + moves["lift"] == 0:
					hard.append(summary + " (a launch family needs a launch, lift or drop)")
			"swing":
				if moves["swing"] == 0:
					hard.append(summary + " (a swing family needs a swing)")
		if (main == "drop" or main == "launch" or main == "lift") and not (family == "tower" or family == "launch"):
			look.append("%s moves mostly by %s but sounds like %s" % [id, main, family])
		elif main == "swing" and moves["swing"] >= 4 and not (family == "swing" or family == "ship" or family == "beasts" or family == "water"):
			look.append("%s moves mostly by swinging but sounds like %s" % [id, family])
	print("audio: %d new rides checked against their movements" % checked)
	for line: String in look:
		print("audio: LOOK " + line)
	assert_eq(hard, PackedStringArray(), "a family does not match what the ride does")
