# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name FireworksArea
extends CommandArea
## Commands for fireworks shows (DESIGN 19.3, 19.4). Editing costs nothing;
## a show is paid each time it runs. Every command has an exact inverse in
## result.inverse, for the editor's own undo (shows are not on the park's undo
## stack, 21.2). The show that is running now cannot be changed or deleted.
##
##   fireworks_show_add {"name", "track"} -> data {"slot"}
##   fireworks_show_set {"slot", and any of "name", "track", "schedule"}
##   fireworks_show_delete {"slot"}
##   fireworks_show_restore {"slot", "show": a saved show}
##   fireworks_cue_add {"slot", "cues": [{"ms", "pad", "effect", "color", "height"}]} -> data {"ids"}
##   fireworks_cue_set {"slot", "cues": [{"id", "ms", "pad", "effect", "color", "height"}]}
##   fireworks_cue_delete {"slot", "ids": [...]}
##   fireworks_cue_restore {"slot", "cues": [{"id", "ms", "pad", "effect", "color", "height"}]}
##
## Errors, each with data for the sentence: no_slot {"slot"}, too_many_shows,
## unknown_id {"track"} or {"cue"}, show_running {"slot"}, too_many_cues
## {"max"}, bad_cue {"index", "field"}, not_a_pad {"index", "pad"},
## cues_past_end {"count"}, slot_taken {"slot"}, bad_value, no_change.

const TYPES: PackedStringArray = [
	"fireworks_show_add", "fireworks_show_set", "fireworks_show_delete", "fireworks_show_restore",
	"fireworks_cue_add", "fireworks_cue_set", "fireworks_cue_delete", "fireworks_cue_restore",
]


func types() -> PackedStringArray:
	return TYPES


# Constructors, for the editor ------------------------------------------------

static func show_add(name: String, track: String) -> Dictionary:
	return {"type": "fireworks_show_add", "name": name, "track": track}


static func show_set(slot: int, fields: Dictionary) -> Dictionary:
	var out: Dictionary = fields.duplicate()
	out["type"] = "fireworks_show_set"
	out["slot"] = slot
	return out


static func show_delete(slot: int) -> Dictionary:
	return {"type": "fireworks_show_delete", "slot": slot}


static func cue(ms: int, pad: int, effect: String, color: String, height: String) -> Dictionary:
	return {"ms": ms, "pad": pad, "effect": effect, "color": color, "height": height}


static func cue_add(slot: int, cues: Array[Dictionary]) -> Dictionary:
	return {"type": "fireworks_cue_add", "slot": slot, "cues": cues}


static func cue_set(slot: int, cues: Array[Dictionary]) -> Dictionary:
	return {"type": "fireworks_cue_set", "slot": slot, "cues": cues}


static func cue_delete(slot: int, ids: Array[int]) -> Dictionary:
	return {"type": "fireworks_cue_delete", "slot": slot, "ids": ids}


# Check and apply -------------------------------------------------------------

func check(park: Park, command: Dictionary) -> CommandResult:
	return _plan(park, command)["result"]


func apply(park: Park, command: Dictionary) -> CommandResult:
	var plan: Dictionary = _plan(park, command)
	var result: CommandResult = plan["result"]
	if not result.ok:
		return result
	var fw: Fireworks = park.day_night.fireworks
	var type: String = str(command["type"])
	var slot: int = int(plan["slot"])
	match type:
		"fireworks_show_add", "fireworks_show_restore":
			fw.shows[slot - 1] = plan["show"]
			result.inverse = [show_delete(slot)]
		"fireworks_show_set":
			var s: Fireworks.Show = fw.show_at(slot)
			var old: Dictionary = {}
			var fields: Dictionary = plan["fields"]
			for key: String in ["name", "track", "schedule"]:
				if not fields.has(key):
					continue
				match key:
					"name":
						old["name"] = s.name
						s.name = fields["name"]
					"track":
						old["track"] = s.track
						s.track = fields["track"]
					"schedule":
						old["schedule"] = Fireworks.SCHEDULES[s.schedule]
						s.schedule = Fireworks.SCHEDULES.find(str(fields["schedule"]))
			result.inverse = [show_set(slot, old)]
		"fireworks_show_delete":
			var gone: Fireworks.Show = fw.show_at(slot)
			fw.shows[slot - 1] = null
			result.inverse = [{"type": "fireworks_show_restore", "slot": slot, "show": gone.to_dict()}]
		"fireworks_cue_add", "fireworks_cue_restore":
			var s2: Fireworks.Show = fw.show_at(slot)
			var ids: Array[int] = []
			for c: Dictionary in plan["cues"]:
				var made: Dictionary = c.duplicate()
				if type == "fireworks_cue_add":
					made["id"] = s2.next_cue
				s2.next_cue = maxi(s2.next_cue, int(made["id"]) + 1)
				s2.cues.append(made)
				ids.append(int(made["id"]))
			s2.sort_cues()
			result.data["ids"] = ids
			result.inverse = [cue_delete(slot, ids)]
		"fireworks_cue_set":
			var s3: Fireworks.Show = fw.show_at(slot)
			var old_cues: Array[Dictionary] = []
			for c: Dictionary in plan["cues"]:
				var at: int = s3.cue_index(int(c["id"]))
				old_cues.append(_cue_out(s3.cues[at], true))
				s3.cues[at] = c.duplicate()
			s3.sort_cues()
			result.inverse = [cue_set(slot, old_cues)]
		"fireworks_cue_delete":
			var s4: Fireworks.Show = fw.show_at(slot)
			var removed: Array[Dictionary] = []
			for id: int in plan["ids"]:
				var at2: int = s4.cue_index(id)
				removed.append(_cue_out(s4.cues[at2], true))
				s4.cues.remove_at(at2)
			result.inverse = [{"type": "fireworks_cue_restore", "slot": slot, "cues": removed}]
	result.data["slot"] = slot
	park.events.push("fireworks.edited", {"slot": slot, "type": type})
	return result


static func _cue_out(c: Dictionary, with_id: bool) -> Dictionary:
	var out: Dictionary = {"ms": int(c["ms"]), "pad": int(c["pad"]), "effect": str(c["effect"]), "color": str(c["color"]), "height": str(c["height"])}
	if with_id:
		out["id"] = int(c["id"])
	return out


## Works out a command. Returns {"result", "slot", and what apply needs}.
## Pure.
func _plan(park: Park, command: Dictionary) -> Dictionary:
	var out: Dictionary = {"result": null, "slot": 0}
	var fw: Fireworks = park.day_night.fireworks
	var type: String = str(command.get("type", ""))
	var now: int = park.clock.tick
	if type == "fireworks_show_add":
		var slot: int = fw.free_slot()
		if slot == 0:
			out["result"] = CommandResult.failure("too_many_shows", {"max": Fireworks.MAX_SHOWS})
			return out
		var track_id: String = CommandInput.get_string(command, "track")
		var track: ShowTrackDef = park.defs.show_track(track_id)
		if track == null:
			out["result"] = CommandResult.failure("unknown_id", {"track": track_id})
			return out
		var s: Fireworks.Show = Fireworks.Show.new()
		s.track = track.id
		s.name = Fireworks.clean_name(CommandInput.get_string(command, "name"))
		if s.name.is_empty():
			s.name = "Show %d" % slot
		out["show"] = s
		out["slot"] = slot
		out["result"] = CommandResult.success(0, 0, {"slot": slot})
		return out
	if not CommandInput.has_int(command, "slot", 1, Fireworks.MAX_SHOWS):
		out["result"] = CommandResult.failure("bad_value", {"field": "slot"})
		return out
	var slot2: int = int(command["slot"])
	out["slot"] = slot2
	var show: Fireworks.Show = fw.show_at(slot2)
	if type == "fireworks_show_restore":
		if show != null:
			out["result"] = CommandResult.failure("slot_taken", {"slot": slot2})
			return out
		var raw: Variant = command.get("show")
		var made: Fireworks.Show = Fireworks.show_from_dict(park, raw) if raw is Dictionary else null
		if made == null:
			out["result"] = CommandResult.failure("bad_value", {"field": "show"})
			return out
		out["show"] = made
		out["result"] = CommandResult.success(0, 0, {"slot": slot2})
		return out
	if show == null:
		out["result"] = CommandResult.failure("no_slot", {"slot": slot2})
		return out
	if fw.run_slot == slot2 and fw.is_running(now):
		out["result"] = CommandResult.failure("show_running", {"slot": slot2})
		return out
	match type:
		"fireworks_show_set":
			return _plan_set(park, command, show, out)
		"fireworks_show_delete":
			out["result"] = CommandResult.success(0, 0, {"slot": slot2})
			return out
		"fireworks_cue_add", "fireworks_cue_restore", "fireworks_cue_set":
			return _plan_cues(park, command, show, type, out)
		"fireworks_cue_delete":
			var ids: Array[int] = []
			var raw_ids: Array = CommandInput.get_array(command, "ids", Fireworks.MAX_CUES)
			if raw_ids.is_empty():
				out["result"] = CommandResult.failure("bad_value", {"field": "ids"})
				return out
			for v: Variant in raw_ids:
				if not CommandInput.is_int(v, 1, 1000000000) or ids.has(int(v)):
					out["result"] = CommandResult.failure("bad_value", {"field": "ids"})
					return out
				if show.cue_index(int(v)) < 0:
					out["result"] = CommandResult.failure("unknown_id", {"cue": int(v)})
					return out
				ids.append(int(v))
			out["ids"] = ids
			out["result"] = CommandResult.success(0, 0, {"slot": slot2})
			return out
	out["result"] = CommandResult.failure("unknown_command")
	return out


func _plan_set(park: Park, command: Dictionary, show: Fireworks.Show, out: Dictionary) -> Dictionary:
	var fields: Dictionary = {}
	var changed: bool = false
	if command.has("name"):
		if not CommandInput.has_string(command, "name", Fireworks.MAX_NAME * 4):
			out["result"] = CommandResult.failure("bad_value", {"field": "name"})
			return out
		var name: String = Fireworks.clean_name(command["name"])
		if name.is_empty():
			out["result"] = CommandResult.failure("bad_value", {"field": "name"})
			return out
		fields["name"] = name
		changed = changed or name != show.name
	if command.has("track"):
		var track: ShowTrackDef = park.defs.show_track(CommandInput.get_string(command, "track"))
		if track == null:
			out["result"] = CommandResult.failure("unknown_id", {"track": CommandInput.get_string(command, "track")})
			return out
		var past: int = 0
		for c: Dictionary in show.cues:
			if int(c["ms"]) >= track.length_s * 1000:
				past += 1
		if past > 0:
			out["result"] = CommandResult.failure("cues_past_end", {"count": past, "length_s": track.length_s})
			return out
		fields["track"] = track.id
		changed = changed or track.id != show.track
	if command.has("schedule"):
		var schedule: String = CommandInput.get_string(command, "schedule")
		if not Fireworks.SCHEDULES.has(schedule):
			out["result"] = CommandResult.failure("bad_value", {"field": "schedule"})
			return out
		fields["schedule"] = schedule
		changed = changed or schedule != Fireworks.SCHEDULES[show.schedule]
	if fields.is_empty():
		out["result"] = CommandResult.failure("bad_value", {"field": "fields"})
		return out
	if not changed:
		out["result"] = CommandResult.failure("no_change")
		return out
	out["fields"] = fields
	out["result"] = CommandResult.success(0, 0, {"slot": int(out["slot"])})
	return out


## Cues for add, restore or set: every field checked, every pad a launch pad
## now, times inside the track, at most 200 in the show.
func _plan_cues(park: Park, command: Dictionary, show: Fireworks.Show, type: String, out: Dictionary) -> Dictionary:
	var raw: Array = CommandInput.get_array(command, "cues", Fireworks.MAX_CUES + 1)
	if raw.is_empty() or raw.size() > Fireworks.MAX_CUES:
		out["result"] = CommandResult.failure("bad_value", {"field": "cues"})
		return out
	var track: ShowTrackDef = park.defs.show_track(show.track)
	var length_ms: int = track.length_s * 1000 if track != null else 0
	var needs_id: bool = type != "fireworks_cue_add"
	var cues: Array[Dictionary] = []
	var ids: Array[int] = []
	for i: int in raw.size():
		var v: Variant = raw[i]
		if not (v is Dictionary):
			out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "cue"})
			return out
		var d: Dictionary = v
		var id: int = 0
		if needs_id:
			if not CommandInput.has_int(d, "id", 1, 1000000000) or ids.has(int(d["id"])):
				out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "id"})
				return out
			id = int(d["id"])
			ids.append(id)
			var known: bool = show.cue_index(id) >= 0
			if type == "fireworks_cue_set" and not known:
				out["result"] = CommandResult.failure("unknown_id", {"cue": id})
				return out
			if type == "fireworks_cue_restore" and known:
				out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "id"})
				return out
		if not CommandInput.has_int(d, "ms", 0, maxi(0, length_ms - 1)):
			out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "ms"})
			return out
		if not CommandInput.has_int(d, "pad", 1, 2147483647):
			out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "pad"})
			return out
		if Fireworks.pad_item(park, int(d["pad"])).is_empty():
			out["result"] = CommandResult.failure("not_a_pad", {"index": i, "pad": int(d["pad"])})
			return out
		var effect: String = CommandInput.get_string(d, "effect")
		var color: String = CommandInput.get_string(d, "color")
		var height: String = CommandInput.get_string(d, "height")
		if not Fireworks.EFFECTS.has(effect):
			out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "effect"})
			return out
		if not Fireworks.COLORS.has(color):
			out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "color"})
			return out
		if not Fireworks.effect_allows(effect, height):
			out["result"] = CommandResult.failure("bad_cue", {"index": i, "field": "height", "effect": effect})
			return out
		cues.append(Fireworks.make_cue(id, int(d["ms"]), int(d["pad"]), effect, color, height))
	var total: int = show.cues.size() + (cues.size() if type != "fireworks_cue_set" else 0)
	if total > Fireworks.MAX_CUES:
		out["result"] = CommandResult.failure("too_many_cues", {"max": Fireworks.MAX_CUES})
		return out
	if type == "fireworks_cue_set":
		var same: bool = true
		for c: Dictionary in cues:
			if show.cues[show.cue_index(int(c["id"]))] != c:
				same = false
		if same:
			out["result"] = CommandResult.failure("no_change")
			return out
	out["cues"] = cues
	out["result"] = CommandResult.success(0, 0, {"slot": int(out["slot"])})
	return out
