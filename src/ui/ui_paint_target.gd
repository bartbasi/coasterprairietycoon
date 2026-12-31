# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPaintTarget
extends RefCounted
## One thing the player can paint: a ride, a stall or a scenery item. The look
## screens ask it what the slots are called, what colors the thing has now,
## which command paints it, and which other things are of the same kind. It
## only reads the park. The commands go out through UiPaintSession.

## "Use for all" is not offered above this many things of one kind.
const ALL_LIMIT: int = 300

var park: Park
## "ride", "stall" or "scenery".
var kind: String = "ride"
var id: int = 0


static func of(shown_park: Park, thing_kind: String, thing_id: int) -> UiPaintTarget:
	var target: UiPaintTarget = UiPaintTarget.new()
	target.park = shown_park
	target.kind = thing_kind
	target.id = thing_id
	return target


## True when the thing is still in the park.
func exists() -> bool:
	if park == null:
		return false
	match kind:
		"ride":
			return park.rides.ride(id) != null
		"stall":
			return park.stalls.stall(id) != null
		"scenery":
			return not park.world.scenery_item(id).is_empty()
	return false


## True when the thing exists and its definition names at least one slot.
func paintable() -> bool:
	return exists() and not slots().is_empty()


## The slot names, one to four, or empty when it cannot be painted.
func slots() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if park == null:
		return out
	match kind:
		"ride":
			var ride: Ride = park.rides.ride(id)
			if ride != null and ride.def != null:
				out = ride.def.paint_slots
		"stall":
			var stall: Stall = park.stalls.stall(id)
			if stall != null and stall.def != null:
				out = stall.def.paint_slots
		"scenery":
			var def: SceneryDef = _scenery_def()
			if def != null:
				out = def.paint_slots
	return out.slice(0, PaintPalette.SLOTS)


## The colors now: four ints, a palette index or -1 for the thing's own color.
func current() -> PackedInt32Array:
	var out: PackedInt32Array = PaintPalette.default_paint()
	if park == null:
		return out
	match kind:
		"ride":
			var ride: Ride = park.rides.ride(id)
			if ride != null:
				out = _four(ride.paint)
		"stall":
			var stall: Stall = park.stalls.stall(id)
			if stall != null:
				out = _four(stall.paint)
		"scenery":
			out = PaintPalette.from_save(park.world.scenery_item(id).get("paint"), PaintPalette.SLOTS)
	return out


## The command that paints this thing.
func command(paint: PackedInt32Array) -> Dictionary:
	return command_for(id, paint)


func command_for(thing_id: int, paint: PackedInt32Array) -> Dictionary:
	var list: Array = PaintPalette.to_save(paint)
	match kind:
		"ride":
			return {"type": "ride_paint", "ride": thing_id, "paint": list}
		"stall":
			return {"type": "stall_paint", "stall": thing_id, "paint": list}
	return {"type": "scenery_paint", "id": thing_id, "paint": list}


## The ride id the builder's Undo needs, 0 for anything else.
func ride_id() -> int:
	return id if kind == "ride" else 0


## The definition id: every thing with the same one is "of the same kind".
func def_id() -> String:
	if park == null:
		return ""
	match kind:
		"ride":
			var ride: Ride = park.rides.ride(id)
			return ride.def.id if ride != null and ride.def != null else ""
		"stall":
			var stall: Stall = park.stalls.stall(id)
			return stall.def.id if stall != null and stall.def != null else ""
		"scenery":
			return str(park.world.scenery_item(id).get("def", ""))
	return ""


## The name of the kind of thing ("Carousel"), from its definition.
func kind_name() -> String:
	if park == null:
		return ""
	match kind:
		"ride":
			var ride: Ride = park.rides.ride(id)
			return ride.def.name if ride != null and ride.def != null else ""
		"stall":
			var stall: Stall = park.stalls.stall(id)
			return stall.def.name if stall != null and stall.def != null else ""
		"scenery":
			var def: SceneryDef = _scenery_def()
			return def.name if def != null else ""
	return ""


## The thing's own name: a ride or stall may have been renamed.
func display_name() -> String:
	if park == null:
		return ""
	match kind:
		"ride":
			var ride: Ride = park.rides.ride(id)
			return ride.name if ride != null else ""
		"stall":
			var stall: Stall = park.stalls.stall(id)
			return stall.name if stall != null else ""
	return kind_name()


## The other things of the same kind, in id order.
func others() -> Array[int]:
	var out: Array[int] = []
	if park == null:
		return out
	var wanted: String = def_id()
	match kind:
		"ride":
			for other: int in park.rides.ids:
				var r: Ride = park.rides.ride(other)
				if other != id and r != null and r.def != null and r.def.id == wanted:
					out.append(other)
		"stall":
			for other: int in park.stalls.ids:
				var s: Stall = park.stalls.stall(other)
				if other != id and s != null and s.def != null and s.def.id == wanted:
					out.append(other)
		"scenery":
			for other: int in park.world.scenery_ids:
				if other != id and str(park.world.scenery_item(other).get("def", "")) == wanted:
					out.append(other)
	return out


## The button words: "Use for all burger stalls", with the count.
func all_words() -> String:
	var count: int = others().size() + 1
	return "Use for all %s (%d)" % [plural(kind_name().to_lower()), count]


## A plain plural of a lower case name: burger stall, burger stalls.
static func plural(word: String) -> String:
	if word.is_empty() or word.ends_with("s"):
		return word
	if word.ends_with("x") or word.ends_with("ch") or word.ends_with("sh"):
		return word + "es"
	if word.ends_with("y") and word.length() > 1 and not "aeiou".contains(word[word.length() - 2]):
		return word.left(word.length() - 1) + "ies"
	return word + "s"


## What UiThumbView needs to draw the thing, with the colors added for the day
## the renderer can draw them (the key "paint" is ignored until then).
func picture_entry(paint: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	var entry: Dictionary = {}
	if park == null:
		return entry
	match kind:
		"ride":
			var ride: Ride = park.rides.ride(id)
			entry = UiCatalog.ride_entry(ride.def) if ride != null else {}
		"stall":
			var stall: Stall = park.stalls.stall(id)
			entry = UiCatalog.stall_entry(stall.def) if stall != null else {}
		"scenery":
			entry = UiCatalog.entry_for_id(park.defs, def_id())
	if not paint.is_empty():
		entry["paint"] = paint
	return entry


## The theme of a scenery item, or "" (the picker then opens on the first one).
func theme_id() -> String:
	if kind != "scenery":
		return ""
	var def: SceneryDef = _scenery_def()
	return def.theme if def != null else ""


## Where the thing stands, for Locate.
func position_in_world() -> Vector3:
	if park == null or kind != "scenery":
		return Vector3.ZERO
	var item: Dictionary = park.world.scenery_item(id)
	if item.is_empty():
		return Vector3.ZERO
	var tile: Vector2i = item["tile"]
	var x: float = (float(tile.x) + 0.5) * World.TILE
	var z: float = (float(tile.y) + 0.5) * World.TILE
	return Vector3(x, park.world.ground_at(x, z), z)


func _scenery_def() -> SceneryDef:
	return park.defs.scenery_item(def_id()) if park != null else null


static func _four(paint: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = PaintPalette.default_paint()
	for i: int in mini(PaintPalette.SLOTS, paint.size()):
		out[i] = paint[i]
	return out
