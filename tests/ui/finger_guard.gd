# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name FingerGuard
extends RefCounted
## What every finger script shares, so a run cannot pass by doing nothing. A
## script counts each step it reports (step), checks that the park screen
## really loaded (loaded), and ends through finish(), which fails the run when
## a step count is short or the screen was missing. The scripts print their
## own "N failed" lines too, but those say nothing about steps that never ran.

## Printed in front of every line, like "finger queue".
var label: String = ""
## Steps reported so far, whether they passed or not.
var steps: int = 0
## Why the run cannot count as passed, besides the failed steps.
var problems: PackedStringArray = PackedStringArray()


func _init(label_in: String = "finger") -> void:
	label = label_in


## One step was done and reported. Call it from the script's say or check.
func step() -> void:
	steps += 1


## True when the shell has a park screen with a park, in the tree. Otherwise
## says why, remembers it for finish(), and returns false: the caller stops.
func loaded(shell: Object, where: String) -> bool:
	var screen: Object = null
	if shell != null and is_instance_valid(shell):
		screen = shell.get("park_screen") as Object
	var why: String = ""
	if screen == null or not is_instance_valid(screen):
		why = "the shell has no park screen"
	elif screen.get("park") == null:
		why = "the park screen has no park"
	elif not (screen as Node).is_inside_tree():
		why = "the park screen is not in the tree"
	if why.is_empty():
		return true
	problems.append("%s: %s" % [where, why])
	print("%s: FAIL %s: the park screen did not load (%s)" % [label, where, why])
	return false


## The exit code for quit(). 1 when a step failed, fewer steps ran than
## expected, or the park screen did not load. expected is the least a clean
## run reports.
func finish(failed: int, expected: int) -> int:
	if steps < expected:
		problems.append("only %d of at least %d steps ran" % [steps, expected])
	print("%s: %d steps done, %d expected at least" % [label, steps, expected])
	# Statics that hold a half painted picture make the engine crash at exit.
	UiMapPicture.forget_all()
	for why: String in problems:
		print("%s: FAIL %s" % [label, why])
	return 1 if failed > 0 or not problems.is_empty() else 0
