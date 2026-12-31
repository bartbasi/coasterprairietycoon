# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiPaintSession
extends RefCounted
## One visit to the look picker, on the park side. Every tap on a color is sent
## to the park at once so the player sees it, but the park's undo list hears
## nothing until the picker is closed. Then the old colors go back and the new
## ones are sent again as one undoable action, so a visit is one undo step.
## Cancel puts the old colors back and leaves no step. Painting is free.

var target: UiPaintTarget
var tools: ToolHost
## The colors when the picker opened.
var original: PackedInt32Array = PaintPalette.default_paint()
## The colors on screen now.
var current: PackedInt32Array = PaintPalette.default_paint()
var finished: bool = false
## What the last refusal said, in words. Empty when nothing was refused.
var problem: String = ""


func _init(thing: UiPaintTarget = null, tool_host: ToolHost = null) -> void:
	target = thing
	tools = tool_host
	if target != null:
		original = target.current()
		current = original.duplicate()


## True when the colors differ from the ones the picker opened with.
func changed() -> bool:
	return current != original


## Shows these colors in the park. Returns false when the park refused them
## (the colors then stay as they were).
func preview(paint: PackedInt32Array) -> bool:
	if finished or target == null or target.park == null:
		return false
	var outcome: CommandResult = target.park.execute(target.command(paint))
	if not outcome.ok:
		problem = UiText.result(target.park, outcome)
		return false
	problem = ""
	current = paint.duplicate()
	return true


## Keeps the colors as one undo step. True when there was nothing to keep or
## the park took them.
func commit() -> bool:
	if finished:
		return true
	finished = true
	if target == null or target.park == null or not changed():
		return true
	var label: String = "colors of %s" % target.display_name()
	# Back to the old colors first, so the undo step puts them back.
	target.park.execute(target.command(original))
	var outcome: CommandResult = _send(target.command(current), label)
	if not outcome.ok:
		problem = UiText.result(target.park, outcome)
		return false
	return true


## Keeps the colors on this thing and on every other thing of its kind, as one
## undo step. Returns how many things now wear them (0 when refused).
func commit_all() -> int:
	if finished:
		return 0
	finished = true
	if target == null or target.park == null:
		return 0
	var park: Park = target.park
	park.execute(target.command(original))
	var commands: Array[Dictionary] = [target.command(current)]
	var others: Array[int] = target.others()
	if others.size() >= UiPaintTarget.ALL_LIMIT:
		problem = "Too many to paint at once."
		return 0
	for other: int in others:
		commands.append(target.command_for(other, current))
	var label: String = "colors of all %s" % UiPaintTarget.plural(target.kind_name().to_lower())
	var done: bool = false
	if tools != null and is_instance_valid(tools):
		done = tools.run_many(commands, label, target.ride_id())
	else:
		done = true
		for command: Dictionary in commands:
			done = park.execute(command).ok and done
	return commands.size() if done else 0


## Puts the old colors back and leaves no undo step.
func cancel() -> void:
	if finished:
		return
	finished = true
	if target == null or target.park == null or not changed():
		return
	target.park.execute(target.command(original))
	current = original.duplicate()


func _send(command: Dictionary, label: String) -> CommandResult:
	if tools != null and is_instance_valid(tools):
		return tools.run(command, label, target.ride_id())
	return target.park.execute(command)
