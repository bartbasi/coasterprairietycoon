# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CommandResult
extends RefCounted
## What a command would do (check) or did (apply). ARCHITECTURE 5.4.

var ok: bool = false
## Empty when ok. Otherwise a stable code such as "no_cash", "blocked",
## "not_owned", "too_high", "terrain", "unknown_id", "bad_value".
var error: String = ""
## Cents the player pays, and cents the player gets back.
var cost: int = 0
var refund: int = 0
## Extra facts for the preview and for the reason text: blocking object names,
## tiles, heights, and the new id ("id") after an apply.
var data: Dictionary = {}
## Commands that undo this one. Filled by apply only. Empty means not undoable.
var inverse: Array[Dictionary] = []


static func success(cost_cents: int = 0, refund_cents: int = 0, extra: Dictionary = {}) -> CommandResult:
	var result: CommandResult = CommandResult.new()
	result.ok = true
	result.cost = cost_cents
	result.refund = refund_cents
	result.data = extra
	return result


static func failure(code: String, extra: Dictionary = {}, cost_cents: int = 0) -> CommandResult:
	var result: CommandResult = CommandResult.new()
	result.error = code
	result.data = extra
	result.cost = cost_cents
	return result
