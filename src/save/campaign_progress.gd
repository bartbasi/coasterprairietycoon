# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CampaignProgress
extends RefCounted
## Which campaign parks the player has won, and the best result of each. It is
## one small JSON file next to the settings, read through the JSON parser and
## checked field by field. A damaged file never stops the game: whatever can not
## be trusted is dropped and the rest is kept. A win is never removed here.
##
## File: {"format": 1, "scenarios": {"<scenario id>": {"won": bool, "year": int,
## "month": int, "months": int, "value": int, "milestones": int}}}
## year and month are the game date of the best win (month 0 is January),
## months is how many months the park had run, value is the park value in
## cents, milestones is the most milestones done in any park of that scenario.

const FORMAT: int = 1
const MAX_BYTES: int = 65536
const MAX_ENTRIES: int = 100
const MAX_ID_LENGTH: int = 40
const MAX_VALUE: int = 1000000000000

## Tests set this to keep the player's real file out of reach.
static var path_override: String = ""
## Tools and bots set this to open every group without wins. The game never does.
static var open_all: bool = false

## Scenario id to its entry.
var entries: Dictionary[String, Dictionary] = {}
## True when the file on disk came from a newer game. It is left alone then.
var from_newer_game: bool = false


## Where the file lives: beside the settings, so a test or tool run (which keeps
## its settings in user://dev/) never touches the player's progress.
static func path() -> String:
	if not path_override.is_empty():
		return path_override
	return SaveStore.settings_path().get_base_dir().path_join("campaign.json")


## Reads the file. Always returns a usable object, empty when there is no file
## or nothing in it can be trusted.
static func load_file() -> CampaignProgress:
	var file_path: String = path()
	if FileAccess.file_exists(file_path + ".tmp"):
		DirAccess.remove_absolute(file_path + ".tmp")
	var made: CampaignProgress = _read(file_path)
	if made != null:
		return made
	made = _read(file_path + ".bak")
	return made if made != null else CampaignProgress.new()


## Checks a text and builds progress from it, or null when it is not a usable
## progress file. Never trusts a field.
static func parse(text: String) -> CampaignProgress:
	var json: JSON = JSON.new()
	if text.length() > MAX_BYTES or json.parse(text) != OK or not (json.data is Dictionary):
		return null
	var data: Dictionary = json.data
	if not CommandInput.has_int(data, "format", 1, 1000000):
		return null
	var made: CampaignProgress = CampaignProgress.new()
	if int(data["format"]) > FORMAT:
		made.from_newer_game = true
		return made
	var list: Variant = data.get("scenarios")
	if not (list is Dictionary):
		return made
	var ids: Array = (list as Dictionary).keys()
	ids.sort()
	for id: Variant in ids:
		if made.entries.size() >= MAX_ENTRIES:
			break
		if not (id is String) or not good_id(id):
			continue
		var item: Variant = (list as Dictionary)[id]
		if not (item is Dictionary):
			continue
		var clean: Dictionary = _clean_entry(item)
		if not clean.is_empty():
			made.entries[id] = clean
	return made


## Scenario ids are 1 to 40 of a to z, 0 to 9, _ and -. A player's own
## scenario (ScenarioDef.PLAYER_PREFIX) never counts (DESIGN 4.3), and
## neither do the editor and the designer.
static func good_id(id: String) -> bool:
	if id.begins_with(ScenarioDef.PLAYER_PREFIX) or id == ScenarioDef.EDITOR_ID or id == ScenarioDef.DESIGNER_ID:
		return false
	return SaveStore.good_slot(id) and id.length() <= MAX_ID_LENGTH


static func _read(file_path: String) -> CampaignProgress:
	if not FileAccess.file_exists(file_path):
		return null
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return null
	var text: String = file.get_as_text()
	file.close()
	return parse(text)


## One entry with every field checked, or {} when it holds nothing.
static func _clean_entry(item: Dictionary) -> Dictionary:
	var won: bool = CommandInput.get_bool(item, "won")
	var out: Dictionary = {
		"won": won,
		"year": 0, "month": 0, "months": 0, "value": 0,
		"milestones": CommandInput.get_int(item, "milestones", 0, 64, 0),
	}
	if won:
		out["year"] = CommandInput.get_int(item, "year", 1, 10000, 1)
		out["month"] = CommandInput.get_int(item, "month", 0, 11, 0)
		out["months"] = CommandInput.get_int(item, "months", 0, 1000000, 0)
		out["value"] = CommandInput.get_int(item, "value", -MAX_VALUE, MAX_VALUE, 0)
	if not won and int(out["milestones"]) == 0:
		return {}
	return out


func is_won(id: String) -> bool:
	return entries.has(id) and bool(entries[id].get("won", false))


## A copy of the entry, or {} when the scenario was never won or touched.
func entry(id: String) -> Dictionary:
	return entries[id].duplicate() if entries.has(id) else {}


## How many of these scenario ids are won.
func wins_among(ids: PackedStringArray) -> int:
	var count: int = 0
	for id: String in ids:
		if is_won(id):
			count += 1
	return count


func won_count() -> int:
	var count: int = 0
	for id: String in entries.keys():
		if bool(entries[id].get("won", false)):
			count += 1
	return count


## Notes a win. The first win is kept. A later win replaces it only when the
## park value was higher (or the same in fewer months). Returns true when
## anything changed. A bad id or bad numbers change nothing.
func record_win(id: String, year: int, month: int, months: int, value: int, milestones: int) -> bool:
	if not good_id(id) or year < 1 or year > 10000 or month < 0 or month > 11 or months < 0 or months > 1000000:
		return false
	if value < -MAX_VALUE or value > MAX_VALUE:
		return false
	if not entries.has(id) and entries.size() >= MAX_ENTRIES:
		return false
	var done: int = clampi(milestones, 0, 64)
	var old: Dictionary = entries.get(id, {})
	var changed: bool = false
	if not bool(old.get("won", false)):
		entries[id] = {"won": true, "year": year, "month": month, "months": months, "value": value, "milestones": maxi(done, int(old.get("milestones", 0)))}
		return true
	var better: bool = value > int(old["value"]) or (value == int(old["value"]) and months < int(old["months"]))
	if better:
		old["year"] = year
		old["month"] = month
		old["months"] = months
		old["value"] = value
		changed = true
	if done > int(old.get("milestones", 0)):
		old["milestones"] = done
		changed = true
	entries[id] = old
	return changed


## Keeps the most milestones done in any park of a scenario. True when it grew.
func record_milestones(id: String, count: int) -> bool:
	if not good_id(id) or count < 1 or count > 64:
		return false
	if not entries.has(id):
		if entries.size() >= MAX_ENTRIES:
			return false
		entries[id] = {"won": false, "year": 0, "month": 0, "months": 0, "value": 0, "milestones": count}
		return true
	if count <= int(entries[id].get("milestones", 0)):
		return false
	entries[id]["milestones"] = count
	return true


func to_dict() -> Dictionary:
	var list: Dictionary = {}
	var ids: Array = entries.keys()
	ids.sort()
	for id: String in ids:
		list[id] = entries[id]
	return {"format": FORMAT, "scenarios": list}


## Writes the file through a temp file and a rename. Returns "" or a plain
## reason. A file from a newer game is never overwritten.
func save_file() -> String:
	if from_newer_game:
		return "Your campaign record is from a newer version of the game. It was left as it is."
	var file_path: String = path()
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	var text: String = JSON.stringify(to_dict(), "", true, true)
	# The same checked write as a park (a short write on a full device is
	# caught, a cut off file never replaces the backup).
	match SaveStore.write_text_file(file_path, text, true):
		"":
			return ""
		"open":
			return "The campaign record could not be saved: the device refused to write the file."
		"full":
			return "The campaign record could not be saved: the device may be full."
		"aside":
			return "The campaign record could not be saved: the old file could not be moved aside."
	return "The campaign record could not be saved: the new file could not be put in place."
