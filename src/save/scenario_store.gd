# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioStore
extends RefCounted
## The player's own scenarios (DESIGN 4.3) as checked JSON files in the
## app's own storage, next to the parks: list, save, rename, copy and
## delete. No import, export or sharing.
##
## A scenario is named by a slot: 1 to 32 of a to z, 0 to 9 and _, never a
## path. Its file is <slot>.json in scenarios_dir() and its scenario id is
## ScenarioDef.PLAYER_PREFIX + slot, so it can never be taken for one of ours
## and never counts for campaign unlocks. A file is scenario data in the
## shape of data/scenarios/ (ScenarioEditor.to_scenario). Every read goes
## through the JSON parser and DefLoader.read_scenario, the same checks as
## our own scenarios plus far ceilings, because a file can be damaged or
## changed by hand: a bad one is refused with a sentence, never a crash.
## Writes go to a temp file and then a rename, with the old file kept aside
## until the new one is in place. Every function that can fail sets
## last_error to a plain sentence.

const GAME_SCENARIOS_DIR: String = "user://scenarios"
## Most saved scenarios, a limit a player can reach but not by accident.
const MAX_SCENARIOS: int = 100
## Far ceiling on one file. A full 128 by 128 map with every scenery item
## the editor allows is about 3 MB.
const MAX_SCENARIO_BYTES: int = 16 * 1024 * 1024
const MAX_SLOT: int = 32

static var last_error: String = ""

## File names Windows keeps for devices. A slot never is one of them.
const WINDOWS_DEVICES: PackedStringArray = ["con", "prn", "aux", "nul", "com1", "com2", "com3", "com4", "com5", "com6",
	"com7", "com8", "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]


## Next to the parks: user://scenarios in the game, the run's dev folder
## otherwise, so tests never touch a player's scenarios.
static func scenarios_dir() -> String:
	if SaveStore.is_exported():
		return GAME_SCENARIOS_DIR
	return SaveStore.parks_dir().get_base_dir().path_join("scenarios")


static func good_slot(slot: String) -> bool:
	if slot.is_empty() or slot.length() > MAX_SLOT:
		return false
	for i: int in slot.length():
		var c: int = slot.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95):
			return false
	return true


static func id_of(slot: String) -> String:
	return ScenarioDef.PLAYER_PREFIX + slot


static func slot_of(id: String) -> String:
	return id.trim_prefix(ScenarioDef.PLAYER_PREFIX) if id.begins_with(ScenarioDef.PLAYER_PREFIX) else ""


## Every saved scenario by name (then slot): {"slot", "id", "name", "blurb",
## "difficulty", "problem"}. A damaged file is listed too, with problem set,
## so it can be deleted.
static func list_scenarios(defs: DefLibrary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: String in _slots():
		var got: Dictionary = load_scenario(slot, defs)
		var def: ScenarioDef = got["def"]
		out.append({
			"slot": slot, "id": id_of(slot), "name": def.name if def != null else slot,
			"blurb": def.blurb if def != null else "", "difficulty": def.difficulty if def != null else 0,
			"problem": str(got["problem"]),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var na: String = str(a["name"]).to_lower()
		var nb: String = str(b["name"]).to_lower()
		return na < nb or (na == nb and str(a["slot"]) < str(b["slot"])))
	return out


static func saved_count() -> int:
	return _slots().size()


## A saved scenario: {"def": ScenarioDef or null, "data": the checked file
## data or {}, "problem": "" or a plain sentence}. def has custom_data set,
## ready for a new Park's scenario.start(), ScenarioEditor.open() or a save.
static func load_scenario(slot: String, defs: DefLibrary) -> Dictionary:
	last_error = ""
	if not good_slot(slot):
		return _refused("That scenario name can't be used.")
	var path: String = _path(slot)
	if FileAccess.file_exists(path + ".tmp"):
		DirAccess.remove_absolute(path + ".tmp")
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		DirAccess.rename_absolute(path + ".bak", path)
	if not FileAccess.file_exists(path):
		return _refused("There is no saved scenario here.")
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _refused("The saved scenario could not be opened.")
	if file.get_length() > MAX_SCENARIO_BYTES:
		file.close()
		return _refused("This file is too large to be a scenario.")
	var text: String = file.get_as_text()
	file.close()
	return read_text(text, slot, defs)


## Checks scenario file text for slot. Pure apart from last_error.
static func read_text(text: String, slot: String, defs: DefLibrary) -> Dictionary:
	if text.length() > MAX_SCENARIO_BYTES:
		return _refused("This file is too large to be a scenario.")
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return _refused("This scenario is damaged and can't be read.")
	var data: Dictionary = json.data
	if data.get("id") != id_of(slot):
		return _refused("This scenario file doesn't match its name.")
	var loader: DefLoader = DefLoader.new()
	var def: ScenarioDef = loader.read_scenario(data, defs)
	if def == null:
		var why: String = loader.errors[0] if not loader.errors.is_empty() else "it is damaged"
		return _refused("This scenario can't be used: %s." % why.left(200))
	def.custom_data = data
	return {"def": def, "data": data, "problem": ""}


## Saves an editing session's scenario. A draft that was saved before goes
## back to its own file (overwrite_scenario); a new one gets a slot from its
## name. Refused while ScenarioEditor.problems() lists anything, or when the
## data does not pass the loader. Sets the draft's id. Returns the slot,
## or "" with last_error.
static func save_session(park: Park) -> String:
	last_error = ""
	if not ScenarioEditor.is_session(park):
		last_error = "Only a scenario being made can be saved."
		return ""
	var slot: String = slot_of(park.scenario.draft.id)
	if slot != "" and good_slot(slot) and _exists(slot):
		last_error = overwrite_scenario(slot, park)
		return slot if last_error == "" else ""
	if saved_count() >= MAX_SCENARIOS:
		last_error = "You have %d saved scenarios. Delete one to save another." % MAX_SCENARIOS
		return ""
	slot = _new_slot(park.scenario.draft.name)
	return slot if _save_as(slot, park) else ""


## Saves an editing session over a saved scenario, in place and atomically,
## keeping its slot and id, so parks made from it keep their link. Returns
## "" or a plain reason (also in last_error).
static func overwrite_scenario(slot: String, park: Park) -> String:
	last_error = ""
	if not good_slot(slot):
		last_error = "That scenario name can't be used."
	elif not _exists(slot):
		last_error = "There is no saved scenario here."
	elif not ScenarioEditor.is_session(park):
		last_error = "Only a scenario being made can be saved."
	else:
		_save_as(slot, park)
	return last_error


## True when any save of the park with this key is on the device: its main
## save or any of its autosaves.
static func _has_saves(key: String) -> bool:
	if SaveStore.has_park(key):
		return true
	for i: int in SaveStore.AUTOSAVE_SLOTS:
		if SaveStore.has_park("%s_auto%d" % [key, i + 1]):
			return true
	return false


static func _exists(slot: String) -> bool:
	return FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot) + ".bak")


static func _save_as(slot: String, park: Park) -> bool:
	var problems: Array[Dictionary] = ScenarioEditor.problems(park)
	if not problems.is_empty():
		last_error = str(problems[0]["text"])
		return false
	var data: Dictionary = ScenarioEditor.to_scenario(park)
	data["id"] = id_of(slot)
	if not _write(slot, data, park.defs):
		return false
	park.scenario.draft.id = id_of(slot)
	return true


## Gives a saved scenario a new name. Its id and slot stay, so parks made
## from it keep their link. Returns "" or a plain reason.
static func rename_scenario(slot: String, new_name: String, defs: DefLibrary) -> String:
	var name: String = ScenarioDraft.clean_text(new_name, ScenarioDraft.MAX_NAME)
	if name.is_empty():
		return "Give the scenario a name."
	var got: Dictionary = load_scenario(slot, defs)
	if got["def"] == null:
		return str(got["problem"])
	var data: Dictionary = got["data"]
	data["name"] = name
	return "" if _write(slot, data, defs) else last_error


## Saves a copy under new_name (or the old name when empty). Returns the new
## slot, or "" with last_error set.
static func copy_scenario(slot: String, new_name: String, defs: DefLibrary) -> String:
	var got: Dictionary = load_scenario(slot, defs)
	if got["def"] == null:
		return ""
	if saved_count() >= MAX_SCENARIOS:
		last_error = "You have %d saved scenarios. Delete one to save another." % MAX_SCENARIOS
		return ""
	var data: Dictionary = (got["data"] as Dictionary).duplicate(true)
	var name: String = ScenarioDraft.clean_text(new_name, ScenarioDraft.MAX_NAME)
	if not name.is_empty():
		data["name"] = name
	var new_slot: String = _new_slot(str(data["name"]))
	data["id"] = id_of(new_slot)
	return new_slot if _write(new_slot, data, defs) else ""


## Deletes a saved scenario. Parks made from it keep their own copy.
## Returns "" or a plain reason.
static func delete_scenario(slot: String) -> String:
	if not good_slot(slot):
		return "That scenario name can't be used."
	for suffix: String in ["", ".bak", ".tmp"]:
		var path: String = _path(slot) + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	return ""


# Files -------------------------------------------------------------------------

static func _path(slot: String) -> String:
	return scenarios_dir().path_join(slot + ".json")


static func _refused(text: String) -> Dictionary:
	last_error = text
	return {"def": null, "data": {}, "problem": text}


static func _slots() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(scenarios_dir()):
		return out
	var names: PackedStringArray = DirAccess.get_files_at(scenarios_dir())
	names.sort()
	for file_name: String in names:
		# A save cut off between its two renames left only the .bak: it is
		# listed, and loading puts it back.
		if file_name.ends_with(".json.bak") and names.has(file_name.trim_suffix(".bak")):
			continue
		var slot: String = file_name.trim_suffix(".bak").trim_suffix(".json")
		if (file_name.ends_with(".json") or file_name.ends_with(".json.bak")) and good_slot(slot):
			out.append(slot)
			if out.size() >= MAX_SCENARIOS:
				break
	return out


## A free slot from the name: lower case letters and digits, others as _,
## then _2, _3 and so on when taken.
static func _new_slot(name: String) -> String:
	var base: String = ""
	for i: int in name.length():
		var c: String = name[i].to_lower()
		var code: int = c.unicode_at(0)
		base += c if (code >= 97 and code <= 122) or (code >= 48 and code <= 57) else "_"
		if base.length() >= MAX_SLOT - 4:
			break
	base = base.lstrip("_").rstrip("_")
	if base.is_empty():
		base = "scenario"
	# Windows keeps these names for devices; the shown name stays.
	if WINDOWS_DEVICES.has(base):
		base += "_1"
	var slot: String = base
	var n: int = 2
	# A park saved under a deleted scenario keeps its save slot (the id):
	# a new scenario never takes that id, so Play can not write over it.
	while _exists(slot) or _has_saves(id_of(slot)):
		slot = "%s_%d" % [base, n]
		n += 1
	return slot


## Checks the data as the loader will read it back, then writes it through a
## temp file and a rename. Sets last_error and returns false on failure.
static func _write(slot: String, data: Dictionary, defs: DefLibrary) -> bool:
	var bad: String = SaveStore.find_bad_value(data, "")
	if bad != "":
		printerr("Scenario save refused, a bug: %s" % bad)
		last_error = "The scenario could not be saved because of a bug (%s)." % bad
		return false
	var text: String = JSON.stringify(data, "", true, true)
	var check: Dictionary = read_text(text, slot, defs)
	if check["def"] == null:
		last_error = "The scenario could not be saved. %s" % str(check["problem"])
		return false
	DirAccess.make_dir_recursive_absolute(scenarios_dir())
	var path: String = _path(slot)
	var had_old: bool = FileAccess.file_exists(path)
	# The same checked write as a park (a short write on a full device is
	# caught, a cut off file never replaces the backup).
	match SaveStore.write_text_file(path, text, true):
		"":
			pass
		"open":
			last_error = "The scenario could not be saved: the device refused to write the file."
			return false
		"full":
			last_error = "The scenario could not be saved: the device may be full."
			return false
		"aside":
			last_error = "The scenario could not be saved: the old file could not be moved aside."
			return false
		_:
			last_error = "The scenario could not be saved: the new file could not be put in place."
			return false
	if had_old:
		DirAccess.remove_absolute(path + ".bak")
	last_error = ""
	return true


# The scenario being made (UI: UiEditorWork) --------------------------------------

## The editing session survives a phone call and a killed app in one slot of
## its own: a park save (SaveStore.park_to_dict) of the session, unfinished
## drafts included. It is never listed with the parks, as Continue or as a
## scenario. Written like the park saves: temp file, rename, old file kept
## as .bak. Read like any save, every field checked. A damaged file is no
## work at all, never an error.
const WORK_FILE: String = "editor_work.json"


## Next to the parks folder, outside it and outside scenarios_dir(), so no
## list ever finds it. The run's dev folder outside the exported game.
static func work_path() -> String:
	if SaveStore.is_exported():
		return "user://".path_join(WORK_FILE)
	return SaveStore.parks_dir().get_base_dir().path_join(WORK_FILE)


## Keeps the session. True when it was written.
static func autosave_session(park: Park) -> bool:
	if park == null or not ScenarioEditor.is_session(park):
		return false
	var data: Dictionary = SaveStore.park_to_dict(park)
	var bad: String = SaveStore.find_bad_value(data, "")
	if bad != "":
		printerr("Scenario work not kept, a bug: %s" % bad)
		return false
	DirAccess.make_dir_recursive_absolute(work_path().get_base_dir())
	return SaveStore._write_atomic(work_path(), JSON.stringify(data, "", true, true), true) == ""


## What is kept, for the start page: {} or {"name": String}. The file is
## read and checked like any save, so a damaged one is never offered; no
## scenario is started.
static func work_summary(defs: DefLibrary) -> Dictionary:
	var got: Dictionary = load_work(defs)
	if got["park"] == null:
		return {}
	var name: String = str(got["name"])
	return {"name": name if not name.is_empty() else "My scenario"}


## The kept session: {"park": the session Park or null, "slot": the saved
## scenario it belongs to or "" for one never saved, "name", "problem": ""
## or a plain sentence}. Also "def": null and "data": {}, the keys of
## load_scenario. Tries the main file, then the backup.
static func load_work(defs: DefLibrary) -> Dictionary:
	var out: Dictionary = {"park": null, "slot": "", "name": "", "def": null, "data": {}, "problem": "Nothing was kept."}
	if FileAccess.file_exists(work_path() + ".tmp"):
		DirAccess.remove_absolute(work_path() + ".tmp")
	for path: String in [work_path(), work_path() + ".bak"]:
		if _work_data(path).is_empty():
			continue
		var park: Park = SaveStore._load_file(path, defs)
		if park == null or not ScenarioEditor.is_session(park):
			out["problem"] = "The scenario you were making could not be read."
			continue
		var draft: ScenarioDraft = park.scenario.draft
		out["park"] = park
		out["slot"] = slot_of(draft.id) if good_slot(slot_of(draft.id)) else ""
		out["name"] = draft.name
		out["problem"] = ""
		return out
	return out


## Forgets the kept session.
static func discard_work() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(work_path() + suffix):
			DirAccess.remove_absolute(work_path() + suffix)


## A work file's parsed data when it looks like a kept session: a park save
## of this game's format or older whose scenario is the editor and holds a
## draft. {} otherwise.
static func _work_data(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	if file.get_length() > SaveStore.MAX_SAVE_BYTES:
		file.close()
		return {}
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data
	if not CommandInput.has_int(data, "format", 1, SaveStore.FORMAT) or data.get("scenario_id") != ScenarioDef.EDITOR_ID:
		return {}
	var scenario: Variant = data.get("scenario")
	if not (scenario is Dictionary) or not ((scenario as Dictionary).get("draft") is Dictionary):
		return {}
	return data
