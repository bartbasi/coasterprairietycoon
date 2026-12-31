# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DesignStore
extends RefCounted
## Saved track designs as checked JSON files in the app's own storage, next
## to the parks (ARCHITECTURE 11, DESIGN 4.4): list, save, rename, copy and
## delete. No import, export or sharing.
##
## A design is named by a slot: 1 to 40 of a to z, 0 to 9, _ and -, never a
## path (SaveStore.good_slot). Its file is <slot>.json in designs_dir(). The
## built-in designs from data/designs/ are listed first with the slot
## "builtin:" + id. They can be placed and copied, never renamed or deleted.
## Every file is read with the JSON parser and checked field by field by
## TrackDesign.from_dict. Writes go to a temp file and then a rename, with
## the old file kept aside until the new one is in place.
## Every function that can fail sets last_error to a plain sentence.

const BUILT_IN_PREFIX: String = "builtin:"
## Where the exported game keeps designs. Never change it: the players'
## designs are there.
const GAME_DESIGNS_DIR: String = "user://designs"
## Most saved designs, a limit a player can reach but not by accident.
const MAX_DESIGNS: int = 200
## Far ceiling on a design file. 600 pieces are about 20 KB.
const MAX_DESIGN_BYTES: int = 1024 * 1024

## Why the last call failed, in plain words, or "".
static var last_error: String = ""

## File names Windows keeps for devices. A slot never is one of them.
const WINDOWS_DEVICES: PackedStringArray = ["con", "prn", "aux", "nul", "com1", "com2", "com3", "com4", "com5", "com6",
	"com7", "com8", "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]


## Next to the parks: user://designs in the game, the run's dev folder
## otherwise, so tests never touch a player's designs.
static func designs_dir() -> String:
	if SaveStore.is_exported():
		return GAME_DESIGNS_DIR
	return SaveStore.parks_dir().get_base_dir().path_join("designs")


static func is_built_in_slot(slot: String) -> bool:
	return slot.begins_with(BUILT_IN_PREFIX)


## Every design: the built-in ones in id order, then the saved ones by name
## (then slot). Each entry: {"slot", "built_in": bool, "design": TrackDesign}.
## A damaged file is listed too, with design.problem set, so it can be
## deleted. At most MAX_DESIGNS saved files are read.
static func list_designs(defs: DefLibrary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in defs.design_ids():
		out.append({"slot": BUILT_IN_PREFIX + id, "built_in": true, "design": defs.designs[id]})
	var saved: Array[Dictionary] = []
	for slot: String in _slots():
		saved.append({"slot": slot, "built_in": false, "design": load_design(slot, defs)})
	saved.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var na: String = (a["design"] as TrackDesign).name.to_lower()
		var nb: String = (b["design"] as TrackDesign).name.to_lower()
		return na < nb or (na == nb and str(a["slot"]) < str(b["slot"])))
	out.append_array(saved)
	return out


## How many designs are saved, built-in ones not counted.
static func saved_count() -> int:
	return _slots().size()


## A design by slot. A missing or bad file gives a design with problem set
## (and last_error the same sentence). Never null.
static func load_design(slot: String, defs: DefLibrary) -> TrackDesign:
	last_error = ""
	if is_built_in_slot(slot):
		var id: String = slot.trim_prefix(BUILT_IN_PREFIX)
		if defs.designs.has(id):
			return defs.designs[id]
		return _refused("This built-in design is not in this version of the game.")
	if not SaveStore.good_slot(slot):
		return _refused("That design name can't be used.")
	var path: String = _path(slot)
	# A leftover temp file is never trusted.
	if FileAccess.file_exists(path + ".tmp"):
		DirAccess.remove_absolute(path + ".tmp")
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		# A save that stopped between its two renames: the old file is whole.
		DirAccess.rename_absolute(path + ".bak", path)
	if not FileAccess.file_exists(path):
		return _refused("There is no saved design here.")
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _refused("The saved design could not be opened.")
	if file.get_length() > MAX_DESIGN_BYTES:
		file.close()
		return _refused("This file is too large to be a track design.")
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return _refused("This design is damaged and can't be read.")
	var data: Dictionary = json.data
	# Only data/ makes built-in designs.
	data.erase("built_in")
	var design: TrackDesign = TrackDesign.from_dict(data, defs)
	design.built_in = false
	last_error = design.problem
	return design


## Saves a good design as a new file. Returns its slot, or "" with
## last_error set.
static func save_new(design: TrackDesign) -> String:
	last_error = ""
	if design == null or design.problem != "":
		last_error = "Only a finished, tested ride can be saved as a design."
		return ""
	if saved_count() >= MAX_DESIGNS:
		last_error = "You have %d saved designs. Delete one to save another." % MAX_DESIGNS
		return ""
	var slot: String = _new_slot(design.name)
	if not _write(slot, design):
		return ""
	return slot


## Saves a good design over a saved one, in place and atomically, so
## Edit then Save keeps its slot. Built-in designs are never overwritten.
## Returns "" or a plain reason.
static func overwrite(slot: String, design: TrackDesign) -> String:
	if is_built_in_slot(slot):
		return "Built-in designs can't be changed. Save it as a new design."
	if not SaveStore.good_slot(slot):
		return "That design name can't be used."
	if design == null or design.problem != "":
		return "Only a finished, tested ride can be saved as a design."
	if not FileAccess.file_exists(_path(slot)) and not FileAccess.file_exists(_path(slot) + ".bak"):
		return "There is no saved design here."
	return "" if _write(slot, design) else last_error


## Gives a saved design a new name. Returns "" or a plain reason.
static func rename_design(slot: String, new_name: String, defs: DefLibrary) -> String:
	if is_built_in_slot(slot):
		return "Built-in designs can't be renamed. Copy one to make your own."
	var name: String = TrackDesign.clean_name(new_name)
	if name.is_empty():
		return "Give the design a name."
	var design: TrackDesign = load_design(slot, defs)
	if design.problem != "":
		return design.problem
	design.name = name
	return "" if _write(slot, design) else last_error


## Saves a copy of any design, built-in ones too, under new_name (or the
## old name when empty). Returns the new slot, or "" with last_error set.
static func copy_design(slot: String, new_name: String, defs: DefLibrary) -> String:
	var design: TrackDesign = load_design(slot, defs)
	if design.problem != "":
		return ""
	var copy: TrackDesign = TrackDesign.from_dict(design.to_dict(), defs)
	copy.built_in = false
	var name: String = TrackDesign.clean_name(new_name)
	if not name.is_empty():
		copy.name = name
	return save_new(copy)


## Deletes a saved design. Returns "" or a plain reason.
static func delete_design(slot: String) -> String:
	if is_built_in_slot(slot):
		return "Built-in designs can't be deleted."
	if not SaveStore.good_slot(slot):
		return "That design name can't be used."
	for suffix: String in ["", ".bak", ".tmp"]:
		var path: String = _path(slot) + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	return ""


# Files -------------------------------------------------------------------------

static func _path(slot: String) -> String:
	return designs_dir().path_join(slot + ".json")


static func _refused(text: String) -> TrackDesign:
	var design: TrackDesign = TrackDesign.new()
	design.problem = text
	last_error = text
	return design


## Saved slots in file name order, at most MAX_DESIGNS.
static func _slots() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(designs_dir()):
		return out
	var names: PackedStringArray = DirAccess.get_files_at(designs_dir())
	names.sort()
	for file_name: String in names:
		# A save cut off between its two renames left only the .bak: it is
		# listed, and loading puts it back.
		if file_name.ends_with(".json.bak") and names.has(file_name.trim_suffix(".bak")):
			continue
		var slot: String = file_name.trim_suffix(".bak").trim_suffix(".json")
		if (file_name.ends_with(".json") or file_name.ends_with(".json.bak")) and SaveStore.good_slot(slot):
			out.append(slot)
			if out.size() >= MAX_DESIGNS:
				break
	return out


## A free slot made from the name: lower case letters and digits, other
## characters as _, then _2, _3 and so on when taken.
static func _new_slot(name: String) -> String:
	var base: String = ""
	for i: int in name.length():
		var c: String = name[i].to_lower()
		var code: int = c.unicode_at(0)
		base += c if (code >= 97 and code <= 122) or (code >= 48 and code <= 57) else "_"
		if base.length() >= 32:
			break
	base = base.strip_edges().lstrip("_").rstrip("_")
	if base.is_empty():
		base = "design"
	# Windows keeps these names for devices; the shown name stays.
	if WINDOWS_DEVICES.has(base):
		base += "_1"
	var slot: String = base
	var n: int = 2
	while FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot) + ".bak"):
		slot = "%s_%d" % [base, n]
		n += 1
	return slot


## Writes the design through a temp file and a rename. The old file, if
## any, is moved aside first and put back if the new one can't go in its
## place. Sets last_error and returns false on failure.
static func _write(slot: String, design: TrackDesign) -> bool:
	var data: Dictionary = design.to_dict()
	data.erase("built_in")
	var bad: String = SaveStore.find_bad_value(data, "")
	if bad != "":
		printerr("Design save refused, a bug: %s" % bad)
		last_error = "The design could not be saved because of a bug (%s)." % bad
		return false
	DirAccess.make_dir_recursive_absolute(designs_dir())
	var path: String = _path(slot)
	var had_old: bool = FileAccess.file_exists(path)
	# The same checked write as a park (a short write on a full device is
	# caught, a cut off file never replaces the backup).
	match SaveStore.write_text_file(path, JSON.stringify(data, "\t", true, true), true):
		"":
			pass
		"open":
			last_error = "The design could not be saved: the device refused to write the file."
			return false
		"full":
			last_error = "The design could not be saved: the device may be full."
			return false
		"aside":
			last_error = "The design could not be saved: the old file could not be moved aside."
			return false
		_:
			last_error = "The design could not be saved: the new file could not be put in place."
			return false
	if had_old:
		DirAccess.remove_absolute(path + ".bak")
	last_error = ""
	return true
