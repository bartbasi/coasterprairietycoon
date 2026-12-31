# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StaffArea
extends CommandArea
## Staff commands (DESIGN 12, ECONOMY 7). None is undoable: the hiring and
## training fees are spent, firing is free, and zones and duties are settings
## (DESIGN 21.2).
##
## Errors: bad_value, unknown_id, not_available, too_many, no_entrance,
## no_cash, max_level (already level 3), training (already training),
## wrong_kind (a duty on a member who is not a handyman, a costume on one who
## is not an entertainer, or a zone copied to another kind), off_map (a zone
## cell outside the map).


static func staff_hire(kind: String) -> Dictionary:
	return {"type": "staff_hire", "kind": kind}


static func staff_fire(staff_id: int) -> Dictionary:
	return {"type": "staff_fire", "id": staff_id}


## Sends a member to train for the next level (DESIGN 12.6).
static func staff_train(staff_id: int) -> Dictionary:
	return {"type": "staff_train", "id": staff_id}


## Sets a member's patrol zone (DESIGN 12.7). cells: [[cell x, cell y], ...]
## with cells of 4 by 4 tiles. An empty list means the whole park.
static func staff_zone(staff_id: int, cells: Array) -> Dictionary:
	return {"type": "staff_zone", "id": staff_id, "cells": cells}


## Copies one member's zone to others of the same kind (DESIGN 12.7).
static func staff_zone_copy(from_id: int, to_ids: Array) -> Dictionary:
	return {"type": "staff_zone_copy", "id": from_id, "to": to_ids}


## Turns a handyman duty on or off (DESIGN 12.2). duty: one of
## StaffStore.DUTIES.
static func staff_duty(staff_id: int, duty: String, on: bool) -> Dictionary:
	return {"type": "staff_duty", "id": staff_id, "duty": duty, "on": on}


## Dresses an entertainer in a costume (DESIGN 12.5, 18.6): one of
## StaffStore.COSTUMES. Cosmetic, free, a setting.
static func staff_costume(staff_id: int, costume: String) -> Dictionary:
	return {"type": "staff_costume", "id": staff_id, "costume": costume}


func types() -> PackedStringArray:
	return PackedStringArray(["staff_hire", "staff_fire", "staff_train", "staff_zone", "staff_zone_copy", "staff_duty", "staff_costume"])


func check(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"staff_hire":
			var kind: Variant = command.get("kind")
			if not (kind is String):
				return CommandResult.failure("bad_value")
			var problem: String = park.staff.hire_problem(park, kind)
			if problem != "":
				return CommandResult.failure(problem, {"kind": kind}, StaffStore.HIRE_FEE)
			return CommandResult.success(StaffStore.HIRE_FEE if park.finance.enabled else 0)
		"staff_fire":
			if _member(park, command) == null:
				return CommandResult.failure("unknown_id")
			return CommandResult.success()
		"staff_train":
			var m: StaffMember = _member(park, command)
			if m == null:
				return CommandResult.failure("unknown_id")
			var fee: int = StaffStore.train_fee(m.level)
			var problem: String = park.staff.train_problem(park, m.id)
			if problem != "":
				return CommandResult.failure(problem, {"id": m.id, "level": m.level}, fee)
			return CommandResult.success(fee if park.finance.enabled else 0, 0, {"level": m.level + 1})
		"staff_zone":
			if _member(park, command) == null:
				return CommandResult.failure("unknown_id")
			var got: Variant = _zone_codes(park, command)
			if got is CommandResult:
				return got
			return CommandResult.success(0, 0, {"cells": (got as PackedInt32Array).size()})
		"staff_zone_copy":
			var from: StaffMember = _member(park, command)
			if from == null:
				return CommandResult.failure("unknown_id")
			var raw: Variant = command.get("to")
			if not (raw is Array) or (raw as Array).size() > StaffStore.MAX_STAFF:
				return CommandResult.failure("bad_value")
			for value: Variant in raw:
				if not CommandInput.is_int(value, 1, CheckedRead.MAX_ID) or park.staff.member(int(value)) == null:
					return CommandResult.failure("unknown_id", {"id": value})
				if park.staff.member(int(value)).kind != from.kind:
					return CommandResult.failure("wrong_kind", {"id": int(value)})
			return CommandResult.success()
		"staff_duty":
			var m: StaffMember = _member(park, command)
			if m == null:
				return CommandResult.failure("unknown_id")
			if not StaffStore.DUTIES.has(CommandInput.get_string(command, "duty")) or not (command.get("on") is bool):
				return CommandResult.failure("bad_value")
			if m.kind != "handyman":
				return CommandResult.failure("wrong_kind", {"id": m.id})
			return CommandResult.success()
		"staff_costume":
			var m: StaffMember = _member(park, command)
			if m == null:
				return CommandResult.failure("unknown_id")
			if not StaffStore.COSTUMES.has(CommandInput.get_string(command, "costume")):
				return CommandResult.failure("bad_value")
			if m.kind != "entertainer":
				return CommandResult.failure("wrong_kind", {"id": m.id})
			return CommandResult.success()
	return CommandResult.failure("unknown_command")


func apply(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"staff_hire":
			var m: StaffMember = park.staff.hire(park, str(command["kind"]))
			return CommandResult.success(StaffStore.HIRE_FEE if park.finance.enabled else 0, 0, {"id": m.id})
		"staff_fire":
			park.staff.fire(park, int(command["id"]))
			return CommandResult.success()
		"staff_train":
			var result: CommandResult = check(park, command)
			park.staff.train(park, int(command["id"]))
			return result
		"staff_zone":
			park.staff.set_zone(int(command["id"]), _zone_codes(park, command))
			return CommandResult.success()
		"staff_zone_copy":
			var codes: PackedInt32Array = park.staff.member(int(command["id"])).zone
			for value: Variant in command["to"]:
				park.staff.set_zone(int(value), codes.duplicate())
			return CommandResult.success()
		"staff_duty":
			park.staff.set_duty(int(command["id"]), str(command["duty"]), bool(command["on"]))
			return CommandResult.success()
		"staff_costume":
			park.staff.set_costume(int(command["id"]), str(command["costume"]))
			return CommandResult.success()
	return CommandResult.failure("unknown_command")


func _member(park: Park, command: Dictionary) -> StaffMember:
	var value: Variant = command.get("id")
	if not CheckedRead.is_int_in(value, 1, CheckedRead.MAX_ID):
		return null
	return park.staff.member(int(value))


## The zone cell codes of a staff_zone command, ascending and without
## repeats, or an error result. Pure.
func _zone_codes(park: Park, command: Dictionary) -> Variant:
	var raw: Variant = command.get("cells")
	if not (raw is Array) or (raw as Array).size() > StaffStore.MAX_ZONE_CELLS:
		return CommandResult.failure("bad_value")
	var grid: Vector2i = StaffStore.zone_grid(park)
	var codes: PackedInt32Array = PackedInt32Array()
	for cell: Variant in raw:
		if not (cell is Array) or (cell as Array).size() != 2 or not CommandInput.is_int(cell[0], 0, 1000000) or not CommandInput.is_int(cell[1], 0, 1000000):
			return CommandResult.failure("bad_value")
		var x: int = int(cell[0])
		var y: int = int(cell[1])
		if x >= grid.x or y >= grid.y:
			return CommandResult.failure("off_map", {"cell": Vector2i(x, y)})
		var code: int = y * StaffStore.ZONE_ROW + x
		var at: int = codes.bsearch(code)
		if at >= codes.size() or codes[at] != code:
			codes.insert(at, code)
	return codes
