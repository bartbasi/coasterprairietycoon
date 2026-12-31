# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignWords
extends RefCounted
## The words for a saved track design: its type, ratings, size and cost, and
## why a park can't build it (UX 5.10, 11.1). Reads a TrackDesign only.


## How a list of designs can be ordered: id and the words on its chip.
const SORTS: Array[Array] = [["type", "By type"], ["excitement", "Most exciting"], ["cost", "Cheapest"]]


## The three ratings, each in words and in numbers: "Excitement High 6.40",
## "Intensity Medium 5.10", "Nausea Mild 2.20". Empty when not tested yet.
static func rating_parts(design: TrackDesign) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if design == null or design.excitement < 0:
		return out
	for pair: Array in [["Excitement", design.excitement], ["Intensity", design.intensity], ["Nausea", design.nausea]]:
		var value: int = maxi(0, int(pair[1]))
		out.append("%s %s %s" % [pair[0], UiKit.rating_word(value), UiKit.rating(value)])
	return out


## "Excitement High 6.40, intensity Medium 5.10, nausea Mild 2.20", or "Not tested yet".
static func ratings(design: TrackDesign) -> String:
	var parts: PackedStringArray = rating_parts(design)
	if parts.is_empty():
		return "Not tested yet"
	return "%s, %s, %s" % [parts[0], parts[1].to_lower(), parts[2].to_lower()]


## The ratings as a row of small labels that wrap, for a card. Not tested yet
## is one label.
static func ratings_row(design: TrackDesign, size_sp: float = 13.0) -> Control:
	var parts: PackedStringArray = rating_parts(design)
	if parts.is_empty():
		return UiKit.label("Not tested yet", size_sp)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(12.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(0.0)))
	for part: String in parts:
		flow.add_child(UiKit.label(part, size_sp, UiPal.INK, false, false))
	return flow


## A key that puts the best first for a sort id. Higher is better for
## excitement, lower for cost. A design that is not tested sorts last.
static func sort_key(design: TrackDesign, mode: String) -> float:
	if design == null or not design.problem.is_empty():
		return INF
	match mode:
		"excitement":
			return -float(design.excitement) if design.excitement >= 0 else 1.0e9
		"cost":
			return float(design.flat_cost)
	return 0.0


## Rows (each with "design") in the order of a sort id other than "type": by the
## key, then by name. The input is not changed.
static func sorted(items: Array[Dictionary], mode: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = items.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka: float = sort_key(a["design"], mode)
		var kb: float = sort_key(b["design"], mode)
		if ka != kb:
			return ka < kb
		return (a["design"] as TrackDesign).name.naturalnocasecmp_to((b["design"] as TrackDesign).name) < 0)
	return out


## "5 by 8 tiles, 14 m high".
static func size(design: TrackDesign) -> String:
	if design == null:
		return ""
	return "%s, %d m high" % [DesignTool.tiles_words(design.box.size.x, design.box.size.y), maxi(0, design.high - design.low)]


## "About $24,000 on flat ground".
static func cost(design: TrackDesign) -> String:
	if design == null:
		return ""
	return "About %s on flat ground" % UiKit.money_whole(design.flat_cost)


## The ride type's name, or "Unknown ride" for a design that did not load.
static func type_name(design: TrackDesign) -> String:
	if design != null and design.ride_def != null:
		return design.ride_def.name
	return "Unknown ride"


## Why this park can't build the design, in words, or "" when it can.
static func why_not(park: Park, design: TrackDesign) -> String:
	if design == null:
		return "That design is gone."
	if not design.problem.is_empty():
		return design.problem
	if park == null:
		return ""
	var why: Dictionary = design.availability(park)
	if not why.is_empty():
		return ToolText.reason(park, CommandResult.failure(str(why["error"]), why))
	# Longer or wider than the whole map: it can't be placed in this park at all.
	var w: World = park.world
	var longest: int = maxi(design.box.size.x, design.box.size.y)
	var shortest: int = mini(design.box.size.x, design.box.size.y)
	if w != null and w.width > 0 and (longest > maxi(w.width, w.height) or shortest > mini(w.width, w.height)):
		return "Too big for this park's map: it needs %s." % DesignTool.tiles_words(longest, shortest)
	return ""


## One line of the list under the name: type, then the built-in mark.
static func kind_line(design: TrackDesign, built_in: bool) -> String:
	var text: String = type_name(design)
	return "%s. Built-in" % text if built_in else text


## The rows of the ready made list and the player's own designs in the Build
## menu: one per design, grouped by ride type, each {"slot", "design",
## "built_in", "type", "why", "heat", "suits"}. why is "" when the park can
## build it. heat is Calm, Medium or Wild. suits is the percent of guests the
## design suits (RideMath.suits_percent), -1 when it was not tested.
static func rows(park: Park, defs: DefLibrary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# The excitement a coaster goal asks for: designs that reach it are marked.
	var wanted: int = GoalStep.excitement_wanted(park)
	# A type the park has for the goal already, or a design too short, is left out.
	var fit: Dictionary = UiText.goal_fit(park) if wanted > 0 else {}
	for entry: Dictionary in listed(defs):
		var design: TrackDesign = entry["design"]
		out.append({
			"goal": wanted > 0 and GoalStep.design_counts(park, design, fit),
			"slot": str(entry["slot"]), "design": design, "built_in": bool(entry["built_in"]),
			"type": type_name(design), "why": why_not(park, design),
			"heat": heat(design), "suits": suits(design),
			"afford": park == null or not park.finance.enabled or design.flat_cost <= park.finance.cash,
		})
	return grouped(out)


## The designs of the last listing. Each saved design takes 6 to 11 ms to read
## and check, so a Build sheet that lists them every time it opens stalls with
## a few dozen saved. The listing is kept while the files stay as they were.
static var _listing: Array[Dictionary] = []
static var _listing_key: String = ""


## DesignStore.list_designs, from the last listing when no design file changed.
## The rows only read the designs: a design is placed from its slot, read again.
static func listed(defs: DefLibrary) -> Array[Dictionary]:
	var key: String = _files_key(defs)
	if key != _listing_key or _listing.is_empty():
		_listing = DesignStore.list_designs(defs)
		_listing_key = key
	return _listing


## A design was saved, renamed, copied or deleted: the next listing is read again.
static func forget_listing() -> void:
	_listing = []
	_listing_key = ""


## What the design files look like now: their names and the times they were written.
static func _files_key(defs: DefLibrary) -> String:
	var dir: String = DesignStore.designs_dir()
	var parts: PackedStringArray = PackedStringArray([str(defs.get_instance_id()), ",".join(defs.design_ids()), dir])
	if not DirAccess.dir_exists_absolute(dir):
		return "|".join(parts)
	for file_name: String in DirAccess.get_files_at(dir):
		parts.append("%s@%d" % [file_name, FileAccess.get_modified_time(dir.path_join(file_name))])
	return "|".join(parts)


## The heats a ready made coaster comes in, mildest first.
const HEATS: PackedStringArray = ["Calm", "Medium", "Wild"]


## How wild a design is: from its intensity once it was tested (the same
## limits the coaster cards use), else from its ride type.
static func heat(design: TrackDesign) -> String:
	if design == null:
		return "Medium"
	if design.intensity >= 0:
		return "Calm" if design.intensity < 400 else ("Medium" if design.intensity < 650 else "Wild")
	return UiCoasterInfo.heat_of(design.ride, "Medium")


## The percent of guests a design suits, or -1 when it was not tested.
static func suits(design: TrackDesign) -> int:
	if design == null:
		return -1
	return RideMath.suits_percent(design.intensity, design.nausea)


## "Excitement 4.2", the number the coaster gets when it is placed and tested on
## open flat ground (stored with the design), cut to one decimal and never rounded
## up, so 3.96 says 3.9 and a 4.0 is really 4.00 or more. "" when not tested.
static func excitement_short(design: TrackDesign) -> String:
	if design == null:
		return ""
	return excitement_of(design.excitement)


## The same words for a number in hundredths, "" when it is not known (below 0).
static func excitement_of(hundredths: int) -> String:
	if hundredths < 0:
		return ""
	return "Excitement %s" % excitement_number(hundredths)


## The number alone, "3.9" for 3.96: cut to one decimal, never rounded up.
static func excitement_number(hundredths: int) -> String:
	return "%d.%d" % [maxi(hundredths, 0) / 100, (maxi(hundredths, 0) % 100) / 10]


## The one plain line on a ready made card: "Calm. Suits about 62% of guests."
static func ready_line(design: TrackDesign) -> String:
	var percent: int = suits(design)
	if percent < 0:
		return "%s." % heat(design)
	return "%s. Suits about %d%% of guests." % [heat(design), percent]


## "About $24,000", for a card. The price on the ghost's button is the exact one.
static func price_short(design: TrackDesign) -> String:
	if design == null:
		return ""
	return "About %s" % UiKit.money_whole(design.flat_cost)


## Rows of the ready made list in the order a new player wants: what the park
## can build now first, and in each part the mildest first, the cheapest first
## inside a heat, then by name. The input is not changed.
static func ready_sorted(items: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = items.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var can_a: bool = str(a["why"]).is_empty()
		if can_a != str(b["why"]).is_empty():
			return can_a
		# Coasters that count for the goal come first, the cheapest first.
		if bool(a.get("goal", false)) != bool(b.get("goal", false)):
			return bool(a.get("goal", false))
		if bool(a.get("goal", false)):
			var goal_a: TrackDesign = a["design"]
			var goal_b: TrackDesign = b["design"]
			if goal_a.flat_cost != goal_b.flat_cost:
				return goal_a.flat_cost < goal_b.flat_cost
		var heat_a: int = HEATS.find(str(a.get("heat", heat(a["design"]))))
		var heat_b: int = HEATS.find(str(b.get("heat", heat(b["design"]))))
		if heat_a != heat_b:
			return heat_a < heat_b
		var da: TrackDesign = a["design"]
		var db: TrackDesign = b["design"]
		if da.flat_cost != db.flat_cost:
			return da.flat_cost < db.flat_cost
		var by_name: int = da.name.naturalnocasecmp_to(db.name)
		if by_name != 0:
			return by_name < 0
		return str(a["slot"]) < str(b["slot"]))
	return out


## Rows (each with "type" and "built_in") grouped by ride type name, the
## player's own designs first inside a type, the store's order kept otherwise.
static func grouped(items: Array[Dictionary]) -> Array[Dictionary]:
	var types: PackedStringArray = PackedStringArray()
	for item: Dictionary in items:
		if not types.has(str(item["type"])):
			types.append(str(item["type"]))
	types.sort()
	var out: Array[Dictionary] = []
	for type_text: String in types:
		for want_built_in: bool in [false, true]:
			for item2: Dictionary in items:
				if str(item2["type"]) == type_text and bool(item2["built_in"]) == want_built_in:
					out.append(item2)
	return out
