# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSaveWords
extends RefCounted
## The words and the grouping of the save lists (UX 10.4a, DESIGN 21.1). Pure:
## it reads the entries SaveStore.list_parks() and list_manual() give and
## makes the lines a row shows and the questions a card asks. Every question
## that could cost a save names it: its name, its park and its date.

const MODE_WORDS: Dictionary[String, String] = {"campaign": "Campaign", "sandbox": "Sandbox"}


static func mode_word(mode: String) -> String:
	return MODE_WORDS.get(mode, mode.capitalize())


static func is_manual(entry: Dictionary) -> bool:
	return str(entry.get("kind", "")) == "manual"


## The key of the park an entry belongs to.
static func park_key(entry: Dictionary) -> String:
	var own: String = str(entry.get("park_key", ""))
	return own if not own.is_empty() else str(entry.get("slot", ""))


## The saves worth listing: not the track designer's field.
static func playable(entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if str(entry.get("scenario", "")) != ScenarioDef.DESIGNER_ID:
			out.append(entry)
	return out


## One entry for each park in progress, newest first: the park's newest main
## or autosave, with "count" (how many saves the park has) and "slots" (their
## names). Manual saves are not parks in progress. entries are newest first.
static func parks_in_progress(entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at: Dictionary[String, int] = {}
	for entry: Dictionary in playable(entries):
		if is_manual(entry):
			continue
		var key: String = park_key(entry)
		if at.has(key):
			var group: Dictionary = out[at[key]]
			group["count"] = int(group["count"]) + 1
			(group["slots"] as Array).append(str(entry.get("slot", "")))
			continue
		var first: Dictionary = entry.duplicate()
		first["count"] = 1
		first["slots"] = [str(entry.get("slot", ""))]
		at[key] = out.size()
		out.append(first)
	return out


## The title of a row: the player's name for a named save, else the park.
static func title(entry: Dictionary) -> String:
	var given: String = str(entry.get("name", ""))
	if is_manual(entry) and not given.is_empty():
		return given
	var park: String = str(entry.get("park_name", ""))
	if not park.is_empty():
		return park
	return given if not given.is_empty() else "A saved park"


## The line under the title: the park (for a named save), the date, the guests.
static func detail(entry: Dictionary, with_count: bool = true, joiner: String = ". ") -> String:
	var bits: PackedStringArray = PackedStringArray()
	var park: String = str(entry.get("park_name", ""))
	if is_manual(entry) and not park.is_empty() and park != title(entry):
		bits.append(park)
	var date: String = str(entry.get("date_text", ""))
	if not date.is_empty():
		bits.append(date)
	if entry.has("guests"):
		var guests: int = int(entry["guests"])
		bits.append("%s guest%s" % [UiKit.number(guests), "" if guests == 1 else "s"])
	if with_count and int(entry.get("count", 1)) > 1:
		bits.append("%d saves" % int(entry["count"]))
	return joiner.join(bits)


## A save as a question names it: "Lake test" (Hills sandbox 64, Day 3 of June, Year 1).
static func named(entry: Dictionary) -> String:
	var more: String = detail(entry, false, ", ")
	return "\"%s\"%s" % [title(entry), (" (%s)" % more) if not more.is_empty() else ""]


static func replace_question(old_save: Dictionary) -> String:
	return "This replaces %s. The old save is gone for good." % named(old_save)


static func delete_save_question(entry: Dictionary) -> String:
	return "This deletes %s. It cannot be brought back." % named(entry)


static func delete_park_question(group: Dictionary) -> String:
	var text: String = "This deletes your park %s" % named(group)
	var count: int = int(group.get("count", 1))
	if count > 1:
		text += " and its %d older saves" % (count - 1)
	text += ". It cannot be brought back."
	return text + " Saves you named yourself stay."


static func open_question(open_name: String, target: Dictionary) -> String:
	return "You are playing %s. If you open %s, you leave it." % [open_name, named(target)]


## A failed write in words, and what it did not do.
static func save_failed(problem: String) -> String:
	var text: String = problem.strip_edges()
	if text.is_empty():
		text = "The park could not be saved."
	if not text.ends_with("."):
		text += "."
	return text + " Your saves were not changed."


static func slots_line(used: int, total: int) -> String:
	return "%d of %d saves used." % [used, total]
