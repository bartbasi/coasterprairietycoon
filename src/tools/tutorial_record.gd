# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TutorialRecord
extends RefCounted
## The tutorial's own small file, next to the settings: how far the player got
## in the tutorial park, whether the tutorial was offered on the first run, and
## whether it was ever finished. It is not part of the park's save, so the save
## format does not change. Read through the JSON parser, every field checked;
## a damaged file gives a fresh record and never stops the game.
##
## File: {"format": 1, "offered": bool, "completed": bool, "park_seed": "123",
## "progress": Tutorial.to_dict()}. park_seed says which tutorial park the
## progress belongs to: a new tutorial park starts fresh.

const FORMAT: int = 1
const MAX_BYTES: int = 16384

## Tests set this to keep the player's real file out of reach.
static var path_override: String = ""

## The first run offer was shown and answered.
var offered: bool = false
## The player went through every step at least once.
var completed: bool = false
## The park seed the progress belongs to, -1 for none.
var park_seed: int = -1
## Tutorial.to_dict() of that park.
var progress: Dictionary = {}
## The file on disk came from a newer game. It is left alone then.
var from_newer_game: bool = false


static func path() -> String:
	if not path_override.is_empty():
		return path_override
	return SaveStore.settings_path().get_base_dir().path_join("tutorial.json")


static func load_file() -> TutorialRecord:
	var file_path: String = path()
	if FileAccess.file_exists(file_path + ".tmp"):
		DirAccess.remove_absolute(file_path + ".tmp")
	if not FileAccess.file_exists(file_path):
		# The app died between the two renames of save_file: the old one is there.
		file_path += ".bak"
		if not FileAccess.file_exists(file_path):
			return TutorialRecord.new()
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return TutorialRecord.new()
	var text: String = file.get_as_text()
	file.close()
	return parse(text)


## Builds a record from text. Never trusts a field; always returns a record.
static func parse(text: String) -> TutorialRecord:
	var made: TutorialRecord = TutorialRecord.new()
	var json: JSON = JSON.new()
	if text.length() > MAX_BYTES or json.parse(text) != OK or not (json.data is Dictionary):
		return made
	var data: Dictionary = json.data
	if not CommandInput.has_int(data, "format", 1, 1000000):
		return made
	if int(data["format"]) > FORMAT:
		made.from_newer_game = true
		return made
	made.offered = CommandInput.get_bool(data, "offered")
	made.completed = CommandInput.get_bool(data, "completed")
	var seed_text: Variant = data.get("park_seed")
	if seed_text is String and (seed_text as String).length() <= 20 and (seed_text as String).is_valid_int():
		made.park_seed = int(seed_text)
	var saved: Variant = data.get("progress")
	if saved is Dictionary and made.park_seed >= 0:
		# Run it through the tutorial's own checks, then keep the clean copy.
		var check: Tutorial = Tutorial.new()
		check.from_dict(saved)
		made.progress = check.to_dict()
	return made


## The progress for this park, in a fresh Tutorial. Empty when the record is
## about another park.
func tutorial_for(seed_value: int) -> Tutorial:
	var made: Tutorial = Tutorial.new()
	if seed_value == park_seed and not progress.is_empty():
		made.from_dict(progress)
	return made


func keep(seed_value: int, tutorial: Tutorial) -> void:
	park_seed = seed_value
	progress = tutorial.to_dict()


func to_dict() -> Dictionary:
	return {
		"format": FORMAT, "offered": offered, "completed": completed,
		"park_seed": str(park_seed) if park_seed >= 0 else "", "progress": progress,
	}


## Writes the file through SaveStore's checked write (a temp file, its size
## checked, then a rename). Returns "" or a reason.
func save_file() -> String:
	if from_newer_game:
		return "The tutorial record is from a newer version of the game. It was left as it is."
	var file_path: String = path()
	DirAccess.make_dir_recursive_absolute(file_path.get_base_dir())
	# The same checked write as a park: a short write on a full device is
	# caught, and a cut off file never replaces the backup.
	match SaveStore.write_text_file(file_path, JSON.stringify(to_dict(), "", true), true):
		"":
			return ""
		"full":
			return "The tutorial record could not be saved. The device may be full."
		_:
			return "The tutorial record could not be saved."
