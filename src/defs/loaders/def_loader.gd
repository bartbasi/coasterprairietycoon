# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DefLoader
extends RefCounted
## Reads data/ into a DefLibrary. The only code that opens definition files.
##
## One JSON object per file. Keys are the field names of the def class. Money
## is in cents, ratings in hundredths, footprint and map_size are [w, h].
## Every field is checked for type and range. A bad field keeps its default
## and adds an error line; an unknown key is skipped with an error line; a
## file with no usable id is skipped. Nothing here can crash on bad data.
##
## data/balance/ files are merged into DefLibrary.balance by key. Their
## values stay as the JSON parser gives them: numbers are floats.

## Far ceilings, never reached by real data.
const MAX_FILE_BYTES: int = 1048576
const MAX_FILES: int = 2000
const MAX_TEXT: int = 4000
const MAX_LIST: int = 2000
const MAX_INT: int = 1000000000

## Folder, and which kind of def its files make.
const FOLDERS: Array[Array] = [
	["rides", "ride"], ["coasters", "ride"], ["stalls", "stall"],
	["scenery", "scenery"], ["scenarios", "scenario"], ["balance", "balance"], ["shows", "show_track"],
	["designs", "design"],
]

## Int ranges by field name. Fields not listed take 0 to MAX_INT.
const RANGES: Dictionary = {
	"phase": [0, 9], "clearance": [0, 128], "excitement": [0, 5000], "intensity": [0, 5000],
	"nausea": [0, 5000], "seats": [0, 1000], "cycle_s": [0, 7200], "duration_min": [0, 7200],
	"duration_max": [0, 7200], "duration_default": [0, 7200], "reliability": [0, 100],
	"wear": [0, 100], "hunger": [-1000, 1000], "thirst": [-1000, 1000],
	"restroom": [-1000, 1000], "energy": [-1000, 1000], "happiness": [-1000, 1000],
	"serve_s": [0, 3600], "places": [0, 100], "value": [0, 12], "difficulty": [1, 5],
	"start_month": [0, 11], "guest_limit": [0, 2000], "park_rating": [0, 1000],
	"loan_rate": [0, 5000], "research_tier": [1, 4], "umbrella_price": [0, 4000],
	"umbrella_stock_cost": [0, 4000], "boats_min": [0, 16], "boats_max": [0, 16], "boats_default": [0, 16],
	"boat_price": [0, 10000000], "boat_run_cost": [0, 10000000],
	"length_s": [60, 180], "tempo_bpm": [40, 240],
	# Guests draw their cash with a 32 bit random range (ScenarioRules).
	"guest_cash_min": [0, 1000000000], "guest_cash_max": [0, 1000000000],
}
## [w, h] fields and their ranges.
const PAIRS: Dictionary = {"footprint": [1, 16], "map_size": [32, 128]}
## Text fields with a fixed set of values.
const CHOICES: Dictionary = {
	"ride": {
		"category": ["coaster", "thrill", "gentle", "water", "transport"],
		"kind": ["flat", "tracked"],
		"mode": ["timed", "power", "circuit", "walkthrough", "show", "boat_hire", "race", "transport"],
	},
	"stall": {
		"kind": ["food", "drink", "shop", "restroom", "facility"],
		"container": ["", "wrapper", "box", "cup"],
		"weather": ["neutral", "cold", "hot"],
		"service": ["", "first_aid", "cash", "photo"],
	},
	"scenery": {
		"kind": ["scenery", "path_item"],
		"role": ["", "bench", "bin", "lamp", "screen", "mister", "launch_pad", "gate", "table", "fountain", "signpost", "neon"],
	},
	"scenario": {
		"admission": ["rides", "entrance", "both"],
		"climate": ["", "temperate", "warm_coast", "highland", "dry_heat"],
		"research_funding": ["none", "low", "normal", "high"],
	},
}

## List fields whose items come from a fixed set, by def kind. Each item at
## most once.
const LIST_CHOICES: Dictionary = {
	"ride": {"extras": ["lights", "effects", "seats", "splash"]},
	"stall": {"recipes": ["standard", "salty", "big", "iced", "sweet"]},
}
## Most train styles one ride type lists (FEATURES F21).
const MAX_TRAIN_STYLES: int = 8

## Problems found by the last load, one line each with file and field.
var errors: PackedStringArray = PackedStringArray()


func load_all(root: String = "res://data") -> DefLibrary:
	errors = PackedStringArray()
	var library: DefLibrary = DefLibrary.new()
	for folder: Array in FOLDERS:
		var dir_path: String = root.path_join(str(folder[0]))
		for file_path: String in _json_files(dir_path):
			var data: Variant = _read_json(file_path)
			if not (data is Dictionary):
				continue
			_add(library, str(folder[1]), str(folder[0]), file_path, data)
	# Sides of walls, fences and hedges need the scenery, read by now.
	var scenario_ids: Array = library.scenarios.keys()
	scenario_ids.sort()
	for sid: Variant in scenario_ids:
		var sdef: ScenarioDef = library.scenarios[sid]
		for line: String in StartingPark.side_problems(sdef.existing, sdef.map, library, true):
			errors.append("scenario %s: %s" % [str(sid), line])
	for line: String in errors:
		printerr("Definition data: " + line)
	return library


## Sorted .json files in a folder. Works on res:// inside an exported build,
## where DirAccess lists the packed files.
func _json_files(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir_path):
		return out
	for file_name: String in DirAccess.get_files_at(dir_path):
		if file_name.get_extension() == "json":
			out.append(dir_path.path_join(file_name))
	out.sort()
	if out.size() > MAX_FILES:
		errors.append("%s: more than %d files, the rest skipped" % [dir_path, MAX_FILES])
		out.resize(MAX_FILES)
	return out


func _read_json(file_path: String) -> Variant:
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		errors.append("%s: cannot open" % file_path)
		return null
	if file.get_length() > MAX_FILE_BYTES:
		errors.append("%s: file too large" % file_path)
		return null
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		errors.append("%s: bad JSON at line %d: %s" % [file_path, json.get_error_line(), json.get_error_message()])
		return null
	if not (json.data is Dictionary):
		errors.append("%s: the file must hold one JSON object" % file_path)
		return null
	return json.data


func _add(library: DefLibrary, kind: String, folder: String, file_path: String, data: Dictionary) -> void:
	if kind == "design":
		_add_design(library, file_path, data)
		return
	if kind == "balance":
		var keys: Array = data.keys()
		keys.sort()
		for key: Variant in keys:
			if not (key is String) or (key as String).length() > 64:
				errors.append("%s: bad key" % file_path)
				continue
			if library.balance.has(key):
				errors.append("%s: %s is already set by another balance file" % [file_path, key])
				continue
			if not _plain(data[key], 0):
				errors.append("%s: %s holds data that is too deep or too big" % [file_path, key])
				continue
			library.balance[key] = data[key]
		return
	var def: RefCounted
	match kind:
		"ride":
			var ride: RideDef = RideDef.new()
			if folder == "coasters":
				ride.kind = "tracked"
			def = ride
		"stall":
			def = StallDef.new()
		"scenery":
			def = SceneryDef.new()
		"scenario":
			def = ScenarioDef.new()
		"show_track":
			def = ShowTrackDef.new()
	var id: Variant = data.get("id")
	if not (id is String) or not _good_id(id):
		errors.append("%s: id is missing or not lower case letters, digits and _; file skipped" % file_path)
		return
	var fields: Dictionary = _fields_of(def)
	var keys: Array = data.keys()
	keys.sort()
	for key: Variant in keys:
		if not (key is String):
			continue
		var name: String = key
		if not fields.has(name):
			errors.append("%s: unknown key %s skipped" % [file_path, name])
			continue
		if kind == "scenario" and ScenarioDef.CODE_ONLY.has(name):
			errors.append("%s: %s can't be set in a file; skipped" % [file_path, name])
			continue
		var problem: String = _set_field(def, kind, name, int(fields[name]), data[name])
		if problem != "":
			errors.append("%s: %s %s; default kept" % [file_path, name, problem])
	# Every tracked ride can be painted: without its own slot names it gets
	# the standard four.
	if kind == "ride" and (def as RideDef).kind == "tracked" and (def as RideDef).paint_slots.is_empty():
		(def as RideDef).paint_slots = PaintPalette.TRACK_SLOTS.duplicate()
	if kind == "scenario":
		var sid: String = (def as ScenarioDef).id
		if sid == ScenarioDef.DESIGNER_ID or sid == ScenarioDef.EDITOR_ID or sid == ScenarioDef.SANDBOX_ID:
			errors.append("%s: the id %s is kept for the track designer; file skipped" % [file_path, sid])
			return
		if sid.begins_with(ScenarioDef.PLAYER_PREFIX):
			errors.append("%s: ids starting with %s are kept for player made scenarios; file skipped" % [file_path, ScenarioDef.PLAYER_PREFIX])
			return
		_check_scenario(def as ScenarioDef, file_path)
	match kind:
		"ride":
			_put(library.rides, def as RideDef, (def as RideDef).id, file_path)
		"stall":
			_put(library.stalls, def as StallDef, (def as StallDef).id, file_path)
		"scenery":
			_put(library.scenery, def as SceneryDef, (def as SceneryDef).id, file_path)
		"scenario":
			_put(library.scenarios, def as ScenarioDef, (def as ScenarioDef).id, file_path)
		"show_track":
			_put(library.show_tracks, def as ShowTrackDef, (def as ShowTrackDef).id, file_path)


## A player made scenario (DESIGN 4.3) from parsed JSON, through the same
## field checks as data/scenarios/ (types, ranges, choices, the objective,
## the milestones, the starting park and the map). Its id must start with
## ScenarioDef.PLAYER_PREFIX. Returns null when anything at all is wrong,
## with the reasons in errors: a player file is never half used.
func read_scenario(data: Dictionary, library: DefLibrary, where: String = "scenario") -> ScenarioDef:
	errors = PackedStringArray()
	var id: Variant = data.get("id")
	if not (id is String) or not _good_id(id) or not (id as String).begins_with(ScenarioDef.PLAYER_PREFIX):
		errors.append("%s: id is missing or does not start with %s" % [where, ScenarioDef.PLAYER_PREFIX])
		return null
	if not _plain(data, 0):
		errors.append("%s: holds data that is too deep or too big" % where)
		return null
	var def: ScenarioDef = ScenarioDef.new()
	var fields: Dictionary = _fields_of(def)
	var keys: Array = data.keys()
	keys.sort()
	for key: Variant in keys:
		if not (key is String):
			errors.append("%s: a key is not text" % where)
			continue
		var name: String = key
		if not fields.has(name) or ScenarioDef.CODE_ONLY.has(name):
			errors.append("%s: unknown key %s" % [where, name.left(64)])
			continue
		var problem: String = _set_field(def, "scenario", name, int(fields[name]), data[name])
		if problem != "":
			errors.append("%s: %s %s" % [where, name, problem])
	_check_scenario(def, where)
	for line: String in StartingPark.side_problems(def.existing, def.map, library, false):
		errors.append("%s: %s" % [where, line])
	for item: String in def.available:
		if not _known_content(library, item):
			errors.append("%s: available names %s, which this game does not have" % [where, item.left(64)])
	for item: String in def.research:
		if not _known_content(library, item):
			errors.append("%s: research names %s, which this game does not have" % [where, item.left(64)])
	if not errors.is_empty():
		return null
	def.custom = true
	return def


## A ride, stall, scenery item or track family this game has.
## Also a whole scenery theme, "theme_" and the theme of a scenery item
## (DESIGN 15.3, Research.THEME_PREFIX).
static func _known_content(library: DefLibrary, id: String) -> bool:
	if library.rides.has(id) or library.stalls.has(id) or library.scenery.has(id):
		return true
	var ids: Array = library.rides.keys()
	ids.sort()
	for ride_id: Variant in ids:
		var families: Variant = library.rides[ride_id].track.get("families")
		if families is Array and (families as Array).has(id):
			return true
	if id.begins_with("theme_"):
		var items: Array = library.scenery.keys()
		items.sort()
		for item_id: Variant in items:
			if "theme_" + library.scenery[item_id].theme == id:
				return true
	return false


## A built-in track design (DESIGN 4.4): the design file shape of
## TrackDesign plus an id, and "built_in": true. Read after the rides, so the
## ride type can be checked. A refused design is skipped with its reason.
func _add_design(library: DefLibrary, file_path: String, data: Dictionary) -> void:
	var id: Variant = data.get("id")
	if not (id is String) or not _good_id(id):
		errors.append("%s: id is missing or not lower case letters, digits and _; file skipped" % file_path)
		return
	if data.get("built_in") != true:
		errors.append("%s: a design in data/ must say \"built_in\": true; file skipped" % file_path)
		return
	var body: Dictionary = data.duplicate()
	body.erase("id")
	# The built-in designs carry their measures; a test proves them (test_design_measures.gd).
	var design: TrackDesign = TrackDesign.from_dict(body, library, true)
	if design.problem != "":
		errors.append("%s: %s File skipped." % [file_path, design.problem])
		return
	design.id = id
	design.built_in = true
	if library.designs.has(id):
		errors.append("%s: id %s is used by another file; file skipped" % [file_path, id])
		return
	library.designs[id] = design


## Most milestones a scenario has (DESIGN 20.4).
const MAX_MILESTONES: int = 5


## The scenario fields with a shape of their own: the objective, the
## milestones, the starting park and the map keys it reads. A bad one is
## reported and falls back to its default (no goal, no milestones, an empty
## park), so the game still runs and the data test fails.
func _check_scenario(def: ScenarioDef, file_path: String) -> void:
	var problem: String = Objectives.objective_problem(def.objective)
	if problem != "":
		errors.append("%s: objective %s; default kept" % [file_path, problem])
		def.objective = {}
	if def.milestones.size() > MAX_MILESTONES:
		errors.append("%s: milestones has more than %d; default kept" % [file_path, MAX_MILESTONES])
		def.milestones = []
	for i: int in def.milestones.size():
		problem = Objectives.milestone_problem(def.milestones[i])
		if problem != "":
			errors.append("%s: milestones[%d] %s; default kept" % [file_path, i, problem])
			def.milestones = []
			break
	var lines: PackedStringArray = StartingPark.problems(def.existing)
	for line: String in lines:
		errors.append("%s: existing %s" % [file_path, line])
	if not lines.is_empty():
		errors.append("%s: existing has problems; default kept" % file_path)
		def.existing = {}
	for line: String in StartingPark.map_problems(def.map):
		errors.append("%s: %s" % [file_path, line])
	for line: String in StartingPark.explicit_map_problems(def.map, def.map_size):
		errors.append("%s: %s" % [file_path, line])
	# What the hills recipe would skip without a word (a list too long, a
	# hill out of range) is a line here, never a quietly flat map.
	for line: String in StartingPark.recipe_problems(def.map, def.map_size):
		errors.append("%s: %s" % [file_path, line])
	problem = VipVisit.problem(def.vip)
	if problem != "":
		errors.append("%s: vip %s; default kept" % [file_path, problem])
		def.vip = {}


func _put(table: Dictionary, def: RefCounted, id: String, file_path: String) -> void:
	if table.has(id):
		errors.append("%s: id %s is used by another file; file skipped" % [file_path, id])
		return
	table[id] = def


static func _good_id(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	for i: int in id.length():
		var c: int = id.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95):
			return false
	return true


## Script fields of a def and their Variant types.
static func _fields_of(def: RefCounted) -> Dictionary:
	var out: Dictionary = {}
	for prop: Dictionary in def.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[str(prop["name"])] = int(prop["type"])
	return out


## Sets one field from JSON. Returns "" or what was wrong.
func _set_field(def: RefCounted, kind: String, name: String, type: int, value: Variant) -> String:
	match type:
		TYPE_INT:
			var r: Array = RANGES.get(name, [0, MAX_INT])
			if not CommandInput.is_int(value, int(r[0]), int(r[1])):
				return "must be a whole number from %d to %d" % [int(r[0]), int(r[1])]
			def.set(name, int(value))
		TYPE_BOOL:
			if not (value is bool):
				return "must be true or false"
			def.set(name, value)
		TYPE_STRING:
			if not (value is String) or (value as String).length() > MAX_TEXT:
				return "must be text"
			var choices: Dictionary = CHOICES.get(kind, {})
			if choices.has(name) and not (choices[name] as Array).has(value):
				return "must be one of %s" % str(choices[name])
			if name == "id" and not _good_id(value):
				return "must be lower case letters, digits and _"
			def.set(name, value)
		TYPE_VECTOR2I:
			var r: Array = PAIRS.get(name, [0, MAX_INT])
			if not (value is Array) or (value as Array).size() != 2 \
					or not CommandInput.is_int(value[0], int(r[0]), int(r[1])) \
					or not CommandInput.is_int(value[1], int(r[0]), int(r[1])):
				return "must be [w, h] with each from %d to %d" % [int(r[0]), int(r[1])]
			def.set(name, Vector2i(int(value[0]), int(value[1])))
		TYPE_PACKED_STRING_ARRAY:
			if not (value is Array) or (value as Array).size() > MAX_LIST:
				return "must be a list of text"
			var out: PackedStringArray = PackedStringArray()
			for item: Variant in value:
				if not (item is String) or (item as String).length() > 200:
					return "must be a list of text"
				out.append(item)
			if name == "paint_slots":
				var problem: String = paint_slots_problem(out)
				if problem != "":
					return problem
			var list_choices: Dictionary = LIST_CHOICES.get(kind, {})
			if list_choices.has(name):
				for i: int in out.size():
					if not (list_choices[name] as Array).has(out[i]) or out.find(out[i]) < i:
						return "must list each of %s at most once" % str(list_choices[name])
			if name == "train_styles":
				if out.size() > MAX_TRAIN_STYLES:
					return "must list at most %d styles" % MAX_TRAIN_STYLES
				for i: int in out.size():
					if not _good_id(out[i]) or out[i].length() > 32 or out.find(out[i]) < i:
						return "must list short lower case ids, each once"
			def.set(name, out)
		TYPE_DICTIONARY:
			if not (value is Dictionary) or not _plain(value, 0):
				return "must be an object of plain data"
			def.set(name, value)
		TYPE_ARRAY:
			# Array[Dictionary] fields (milestones).
			if not (value is Array) or (value as Array).size() > MAX_LIST:
				return "must be a list of objects"
			var list: Array[Dictionary] = []
			for item: Variant in value:
				if not (item is Dictionary) or not _plain(item, 0):
					return "must be a list of objects"
				list.append(item)
			def.set(name, list)
		_:
			return "has a type the loader cannot read"
	return ""


## Why a "paint_slots" list is refused, or "": 1 to PaintPalette.SLOTS
## names, each a short word or two that is not empty. Pure.
static func paint_slots_problem(names: PackedStringArray) -> String:
	if names.is_empty() or names.size() > PaintPalette.SLOTS:
		return "must list 1 to %d slot names" % PaintPalette.SLOTS
	for slot: String in names:
		if slot.strip_edges().is_empty() or slot.length() > PaintPalette.SLOT_NAME_MAX:
			return "must hold names of 1 to %d characters" % PaintPalette.SLOT_NAME_MAX
	return ""


## Plain JSON data inside the depth and size ceilings.
static func _plain(v: Variant, depth: int) -> bool:
	if depth > 8:
		return false
	if v is Array:
		if (v as Array).size() > MAX_LIST:
			return false
		for item: Variant in v:
			if not _plain(item, depth + 1):
				return false
		return true
	if v is Dictionary:
		if (v as Dictionary).size() > MAX_LIST:
			return false
		for key: Variant in (v as Dictionary).keys():
			if not (key is String) or not _plain(v[key], depth + 1):
				return false
		return true
	if v is String:
		return (v as String).length() <= MAX_TEXT
	return v == null or v is bool or v is float or v is int
