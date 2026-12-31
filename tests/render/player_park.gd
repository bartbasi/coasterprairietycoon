# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Grows a park the way a player has it after an hour or two, for looking at
## the art: a new park of a scenario, played by the bot's autopilot (flat
## rides, stalls, paths, queues, staff and its hand built coaster) for some
## days, then saved with SaveStore and copied to out. tests/render/
## coaster_park.gd adds ready made coasters to it after.
##     BATCH_OFF=1 bash scripts/cpu.sh 600 --path . --script res://tests/render/player_park.gd -- scenario=<id> days=<n> out=<file.json>

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

var args: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	var id: String = str(args.get("scenario", ParkSetup.SLICE))
	var days: int = int(args.get("days", "60"))
	var park: Park = ParkSetup.new_park(7, id)
	if park == null:
		print("GROW no park for ", id)
		quit(1)
		return
	var bot: RefCounted = Autopilot.new()
	for d: int in days:
		bot.run(park, SimClock.TICKS_PER_DAY)
	park.events.drain()
	print("GROW %s after %d days: %s" % [id, days, ParkSetup.line(park)])
	for line: String in bot.notes:
		print("GROW note: ", line)
	var slot: String = "grow_" + id
	SaveStore.use_dev_folder("player_park")
	var problem: String = SaveStore.save_park(park, slot)
	if problem != "":
		print("GROW save failed: ", problem)
		quit(1)
		return
	var from: String = SaveStore.parks_dir().path_join(slot + ".json")
	var err: Error = DirAccess.copy_absolute(ProjectSettings.globalize_path(from), str(args.get("out", "")))
	print("GROW saved to %s (%s)" % [args.get("out", ""), error_string(err)])
	quit(0)
