# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCatalog
extends RefCounted
## What the build menus offer: the definitions the scenario allows, as plain
## entries a menu can list. Reads definitions only.
##
## An entry: {"kind": "ride" | "stall" | "item" | "scenery", "id", "name",
## "blurb", "cost": int cents, "per_tile": bool, "tracked": bool, "group",
## "icon", "stat", "model", "params", "size", "locked"}. A locked entry waits on research. `group` is the chip the entry
## sits under. `stat` is the short line under the name. `model`, `params` and
## `size` say which model to draw for the picture; a tracked coaster has no
## model and gets a painted picture.

## How many of the last researched items count as new, and the tip id prefix
## that remembers the player has picked one.
const NEW_LAST: int = 3
const NEW_SEEN: String = "seen:"
const BUILD_GROUPS: PackedStringArray = ["Coasters", "Thrill", "Gentle", "Transport", "Water", "Food and drink", "Shops", "Facilities"]
const SCENERY_GROUPS: PackedStringArray = ["Scenery", "Path items"]
## The scenery sheet's kind chips (UX 5.3) and its theme chips: General (no
## theme) first, then the eight themes.
const SCENERY_KINDS: PackedStringArray = ["Trees and plants", "Gardens", "Walls and fences", "Roofs", "Props", "Fountains", "Path items"]
const SCENERY_THEMES: PackedStringArray = ["", "candy", "castle", "fairground", "jungle", "pirate", "space", "spooky", "western"]
## The chip of the items that go on a wall (posters, neon, awnings). They sit under
## their own kind too.
const ON_WALLS: String = "On walls"
## The chip of the items picked lately, and how many it holds.
const RECENT: String = "Used lately"
const RECENT_MAX: int = 8

## The scenery ids placed lately, newest first, for this session.
static var recent: PackedStringArray = PackedStringArray()


## Remembers that this scenery id was chosen. Newest first, at most RECENT_MAX.
static func note_recent(id: String) -> void:
	var at: int = recent.find(id)
	if at >= 0:
		recent.remove_at(at)
	recent.insert(0, id)
	while recent.size() > RECENT_MAX:
		recent.remove_at(recent.size() - 1)


## The theme chip's words.
static func theme_words(theme: String) -> String:
	return "General" if theme.is_empty() else theme.capitalize()


## The kind chip an item sits under.
static func scenery_kind(item: SceneryDef) -> String:
	if item.kind == "path_item":
		return "Path items"
	match str(item.model_params.get("piece", "")):
		"tree", "plant":
			return "Trees and plants"
		"garden":
			return "Gardens"
		"wall", "fence", "screen":
			return "Walls and fences"
		"roof":
			return "Roofs"
		"fountain", "water":
			return "Fountains"
		"bench", "bin", "lamp":
			return "Path items"
	return "Props"


## True when the menu lists this id: the scenario allows it now, or it is
## waiting on research (then the card shows a lock). With no scenario
## everything is listed.
static func offered(park: Park, id: String) -> bool:
	if park == null or park.scenario == null or park.scenario.def == null:
		return true
	return RideArea.is_available(park, id) or park.research.is_locked(park, id)


## True when the id is listed but still has to be researched.
static func locked(park: Park, id: String) -> bool:
	if park == null or park.scenario == null or park.scenario.def == null:
		return false
	return park.research.is_locked(park, id) and not RideArea.is_available(park, id)


## How wild a ride is, for the Calm, Medium and Wild filter: from its base
## intensity (hundredths), or from its kind when it has none.
const HEATS: PackedStringArray = ["Calm", "Medium", "Wild"]
static func ride_heat(def: RideDef) -> String:
	if def.intensity > 0:
		return "Calm" if def.intensity < 300 else ("Medium" if def.intensity < 600 else "Wild")
	match def.category:
		"gentle", "transport":
			return "Calm"
		"water", "thrill":
			return "Medium"
	return "Wild"


## A number to sort rides by how thrilling they are: base excitement plus
## intensity, in hundredths. A coaster, with no base ratings, counts as 1,000.
static func ride_thrill(def: RideDef) -> int:
	if def.kind == "tracked":
		return 1000
	return def.excitement + def.intensity


## The picture entry for a ride that stands in the park: what UiThumbView needs
## to draw it. A coaster is painted, a flat ride is drawn from its model.
static func ride_entry(def: RideDef) -> Dictionary:
	if def == null:
		return {}
	var tracked: bool = def.kind == "tracked"
	return {
		"kind": "ride", "id": def.id, "name": def.name, "tracked": tracked,
		"group": _ride_group(def.category), "icon": ride_icon(def),
		"model": "" if tracked else def.model, "params": {} if tracked else def.model_params,
		"size": Vector3(def.footprint.x * 4.0 - 0.6, maxf(2.0, float(def.clearance) * 0.6), def.footprint.y * 4.0 - 0.6),
	}


## The picture entry for any def id a research list can hold: a ride, a stall or
## a scenery item. Empty when the id is none of them.
static func entry_for_id(defs: DefLibrary, id: String) -> Dictionary:
	if defs == null:
		return {}
	if defs.rides.has(id):
		return ride_entry(defs.rides[id])
	if defs.stalls.has(id):
		return stall_entry(defs.stalls[id])
	if defs.scenery.has(id):
		var item: SceneryDef = defs.scenery[id]
		var is_item: bool = item.kind == "path_item"
		return {
			"kind": "item" if is_item else "scenery", "id": item.id, "name": item.name, "tracked": false,
			"group": "Path items" if is_item else "Scenery", "icon": _scenery_icon(item),
			"model": item.model, "params": item.model_params, "size": Vector3(3.0, 3.0, 3.0),
		}
	return {}


## The same for a stall or a facility.
static func stall_entry(stall: StallDef) -> Dictionary:
	if stall == null:
		return {}
	return {
		"kind": "stall", "id": stall.id, "name": stall.name, "tracked": false,
		"group": _stall_group(stall.kind), "icon": _stall_icon(stall),
		"model": stall.model, "params": stall.model_params, "size": Vector3(3.4, 3.2, 3.4),
	}


static func build_entries(park: Park, defs: DefLibrary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if defs == null:
		return out
	var ride_ids: Array = defs.rides.keys()
	ride_ids.sort()
	for id: Variant in ride_ids:
		var def: RideDef = defs.rides[id]
		if def == null or not offered(park, def.id) or UiCoasterInfo.hidden(def.id):
			continue
		var tracked: bool = def.kind == "tracked"
		var per_tile: int = int(def.track.get("track_price", 0)) if tracked else 0
		out.append({
			"kind": "ride", "id": def.id, "name": def.name, "blurb": def.blurb,
			"cost": per_tile if tracked and per_tile > 0 else def.build_cost,
			"per_tile": tracked and per_tile > 0, "tracked": tracked,
			"group": _ride_group(def.category), "icon": ride_icon(def),
			"small": def.small_riders, "who": _ride_who(def), "sign": _ride_sign(def), "sign_icon": _sign_icon(_ride_sign(def)), "new": is_new(park, def.id),
			"stat": _ride_stat(def, tracked) + ("" if def.small_riders else "\nNot for small children"), "model": "" if tracked else def.model,
			"params": {} if tracked else def.model_params,
			"locked": locked(park, def.id), "size": Vector3(def.footprint.x * 4.0 - 0.6, maxf(2.0, float(def.clearance) * 0.6), def.footprint.y * 4.0 - 0.6),
			"heat": ride_heat(def), "thrill": ride_thrill(def), "area": def.footprint.x * def.footprint.y if not tracked else 999,
		})
		if tracked and def.category == "coaster":
			# What the pick a coaster list shows (UiCoasterCards).
			var last: Dictionary = out[out.size() - 1]
			last["cgroup"] = UiCoasterInfo.group_of(def.id)
			last["heat"] = UiCoasterInfo.heat_of(def.id, str(last["heat"]))
			last["character"] = UiCoasterInfo.line_of(def.id, def.blurb)
			last["ratings"] = UiCoasterInfo.ratings_text(def.id)
			last["facts"] = UiCoasterInfo.facts_text(def)
			last["unlock"] = UiCoasterInfo.unlock_text(park, def.id) if bool(last["locked"]) else ""
	var stall_ids: Array = defs.stalls.keys()
	stall_ids.sort()
	for id2: Variant in stall_ids:
		var stall: StallDef = defs.stalls[id2]
		if stall == null or not offered(park, stall.id):
			continue
		out.append({
			"kind": "stall", "id": stall.id, "name": stall.name, "blurb": stall.blurb,
			"cost": stall.build_cost, "per_tile": false, "tracked": false,
			"group": _stall_group(stall.kind), "icon": _stall_icon(stall),
			"stat": _stall_stat(stall), "who": _stall_who(stall), "sign": _stall_sign(stall), "sign_icon": _sign_icon(_stall_sign(stall)), "new": is_new(park, stall.id), "model": stall.model, "params": stall.model_params,
			"locked": locked(park, stall.id), "size": Vector3(3.4, 3.2, 3.4),
		})
	return out


static func scenery_entries(park: Park, defs: DefLibrary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if defs == null:
		return out
	var ids: Array = defs.scenery.keys()
	ids.sort()
	for id: Variant in ids:
		var item: SceneryDef = defs.scenery[id]
		if item == null or not offered(park, item.id):
			continue
		var is_item: bool = item.kind == "path_item"
		out.append({
			"kind": "item" if is_item else "scenery", "id": item.id, "name": item.name,
			"blurb": _scenery_blurb(item), "cost": item.build_cost, "per_tile": false, "tracked": false,
			"group": "Path items" if is_item else "Scenery", "icon": _scenery_icon(item),
			"stat": _scenery_blurb(item) + (" %s a month." % UiKit.money_whole(item.run_cost) if item.run_cost > 0 else ""), "who": "", "sign": "", "sign_icon": &"", "new": is_new(park, item.id), "model": item.model, "params": item.model_params,
			"locked": locked(park, item.id), "size": Vector3(3.0, 3.0, 3.0),
			"theme": item.theme, "kind_label": scenery_kind(item), "face": item.face,
		})
	return out


## The icon for a menu chip.
static func group_icon(group: String) -> StringName:
	match group:
		"Coasters":
			return &"coaster"
		"Thrill":
			return &"thrill"
		"Gentle":
			return &"gentle"
		"Transport":
			return &"path"
		"Water":
			return &"cups"
		"Food and drink":
			return &"burger"
		"Shops":
			return &"stall"
		"Facilities":
			return &"restroom"
		"Scenery":
			return &"scenery"
		"Path items":
			return &"bench"
	return &"star"


## The chips that have at least one entry, in menu order.
static func groups_of(entries: Array[Dictionary], order: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for group: String in order:
		for entry: Dictionary in entries:
			if str(entry["group"]) == group:
				out.append(group)
				break
	return out


static func _ride_group(category: String) -> String:
	match category:
		"coaster":
			return "Coasters"
		"thrill":
			return "Thrill"
		"transport":
			return "Transport"
		"water":
			return "Water"
	return "Gentle"


static func _stall_group(kind: String) -> String:
	match kind:
		"food", "drink":
			return "Food and drink"
		"shop":
			return "Shops"
	return "Facilities"


## The icon for a ride: coasters get the coaster, a few flat rides get their
## own, and the rest get the gentle or thrill icon from their category.
static func ride_icon(def: RideDef) -> StringName:
	if def == null:
		return &"ride"
	if def.kind == "tracked":
		return &"coaster" if def.category == "coaster" else (&"thrill" if def.category == "thrill" else &"gentle")
	var text: String = def.id + " " + def.name.to_lower()
	if text.contains("carousel"):
		return &"carousel"
	if text.contains("cup"):
		return &"cups"
	if text.contains("ship"):
		return &"ship"
	if def.category == "thrill":
		return &"thrill"
	return &"gentle"


## One short line about a ride: how exciting it is and how many it seats.
static func _ride_stat(def: RideDef, tracked: bool) -> String:
	if tracked:
		var facts: String = UiCoasterInfo.facts_text(def)
		return facts if not facts.is_empty() else "Piece by piece."
	var bits: PackedStringArray = PackedStringArray()
	if def.excitement > 0:
		bits.append("Excitement %.1f" % (float(def.excitement) / 100.0))
	if def.seats > 0:
		bits.append("Seats %d" % def.seats)
	if bits.is_empty():
		return def.blurb
	return ", ".join(bits)


## The word on the small sign of a ride card: who the ride is for.
## Families, Everyone, Bigger kids or Brave guests.
static func _ride_sign(def: RideDef) -> String:
	match def.category:
		"gentle":
			if not def.small_riders:
				return "Bigger kids"
			if def.seats >= 40:
				return "Everyone"
			return "Families"
		"thrill":
			return "Brave guests"
	return "Everyone"


## The word on the small sign of a stall card.
static func _stall_sign(stall: StallDef) -> String:
	match stall.kind:
		"food":
			return "Hungry guests"
		"drink":
			return "Thirsty guests"
		"shop":
			return "Shoppers"
	return "Everyone"


## The small picture beside the word, so the sign is more than a word and a color.
static func _sign_icon(sign_word: String) -> StringName:
	match sign_word:
		"Brave guests":
			return &"thrill"
		"Hungry guests":
			return &"burger"
		"Thirsty guests":
			return &"drink"
		"Shoppers":
			return &"stall"
		"Bigger kids":
			return &"flat_face"
	return &"smile" if sign_word == "Families" else &"guests"


## What a ride does for guests, in a few words ("Gentle. Families love it.").
## Empty for a coaster: its card has its own ratings.
static func _ride_who(def: RideDef) -> String:
	match def.category:
		"gentle":
			if not def.small_riders:
				return "Gentle. For bigger kids and grown-ups."
			if def.seats >= 40:
				return "Gentle. Carries a crowd."
			if def.excitement >= 200:
				return "Gentle. Families love it."
			return "Gentle. Good for little ones."
		"thrill":
			return "Thrilling. For brave guests."
		"water":
			return "Splashy. Best on a warm day."
		"transport":
			return "Carries guests across the park."
	return ""


## What a stall does for guests.
static func _stall_who(stall: StallDef) -> String:
	match stall.kind:
		"food":
			return "Fills hungry guests."
		"drink":
			return "Cools thirsty guests."
		"shop":
			return "Guests buy a keepsake."
		"restroom":
			return "Keeps the park pleasant."
	return ""


## The line in the tool strip while a ride, stall or item is being placed and
## the spot is good: what it is and what it does for guests ("Carousel. Gentle.
## Families love it."). The price is on the Place button already.
static func placing_words(defs: DefLibrary, kind: String, id: String) -> String:
	if defs == null:
		return ""
	match kind:
		"ride":
			var def: RideDef = defs.ride(id)
			if def == null:
				return ""
			var who: String = _ride_who(def)
			var said: String = who if not who.is_empty() else def.blurb
			# At large text the strip is short of room: the picture shows the name.
			return said if UiScale.text_scale > 1.3 else "%s. %s" % [def.name, said]
		"stall":
			var stall: StallDef = defs.stalls.get(id) as StallDef
			if stall == null:
				return ""
			var line: String = _stall_who(stall)
			var said2: String = line if not line.is_empty() else stall.blurb
			return said2 if UiScale.text_scale > 1.3 else "%s. %s" % [stall.name, said2]
	return ""


## True for one of the last items the park finished researching that the
## player has not picked yet. The card then wears a "New" tag.
static func is_new(park: Park, id: String) -> bool:
	if park == null or park.research == null or UiSettings.tip_seen(NEW_SEEN + id):
		return false
	var done: PackedStringArray = park.research.done
	return done.slice(maxi(0, done.size() - NEW_LAST)).has(id)


## Remembers that the player has seen this item, so the tag goes.
static func mark_seen(id: String) -> void:
	UiSettings.mark_tip(NEW_SEEN + id)


static func _stall_stat(stall: StallDef) -> String:
	if stall.kind == "restroom":
		return "Guests use it when they need to."
	if stall.item_name.is_empty():
		return stall.blurb
	return "Sells %s for %s" % [stall.item_name.to_lower(), UiKit.price(stall.base_price)]


static func _stall_icon(stall: StallDef) -> StringName:
	if stall.kind == "drink":
		return &"drink"
	if stall.kind == "restroom":
		return &"restroom"
	if stall.kind == "shop":
		return &"stall"
	if (stall.id + stall.name.to_lower()).contains("fries"):
		return &"fries"
	return &"burger"


static func _scenery_icon(item: SceneryDef) -> StringName:
	match item.role:
		"bench":
			return &"bench"
		"bin":
			return &"bin"
		"lamp":
			return &"star"
	return &"scenery"


static func _scenery_blurb(item: SceneryDef) -> String:
	match item.role:
		"bench":
			return "Guests sit here to rest."
		"bin":
			return "Guests put litter here."
		"lamp":
			return "Lights the path."
	if not item.theme.is_empty():
		return "%s look. Guests like to walk past it." % item.theme.replace("_", " ").capitalize()
	return "Guests like to walk past it."
