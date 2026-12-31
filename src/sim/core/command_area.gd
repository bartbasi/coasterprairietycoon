# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name CommandArea
extends RefCounted
## One area's command handlers. Each area folder extends this once and Park
## holds a fixed list of areas (ARCHITECTURE 5.4).


## The command types this area handles.
func types() -> PackedStringArray:
	return PackedStringArray()


## Pure. Never changes the park, never draws a random number, never queues work.
func check(_park: Park, _command: Dictionary) -> CommandResult:
	return CommandResult.failure("not_built")


## Applies a command that has just passed check(). Pays or refunds through
## park.finance, marks the world dirty, pushes events, fills result.inverse.
func apply(_park: Park, _command: Dictionary) -> CommandResult:
	return CommandResult.failure("not_built")


## For an area whose check works out a plan its apply needs again (a
## parsed design): {"result": CommandResult, ...the plan}, or {} when the
## area has none (then Park checks with check()). Pure, as check().
func plan_of(_park: Park, _command: Dictionary) -> Dictionary:
	return {}


## Applies a command with the plan plan_of() just made for it, the park
## unchanged since: Park.apply_pending calls it right after plan_of(), for
## that command only, and drops the plan after. Only an area whose plan_of()
## returns a plan is called with one.
func apply_plan(park: Park, command: Dictionary, _plan: Dictionary) -> CommandResult:
	return apply(park, command)
