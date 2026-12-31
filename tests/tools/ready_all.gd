# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A measuring run, not a test: every ready made coaster a park can build, placed
## by the two taps, joined, tested and opened. One line each: how it ended and
## how many ticks it took.
##     bash scripts/cpu.sh 900 --headless --path . --script res://tests/tools/ready_all.gd -- --park=sandbox_meadow --from=0 --count=10

const MAX_TICKS: int = 12000


func _initialize() -> void:
	var park_id: String = "sandbox_meadow"
	var from: int = 0
	var count: int = 1000
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--park="):
			park_id = arg.trim_prefix("--park=")
		elif arg.begins_with("--from="):
			from = int(arg.trim_prefix("--from="))
		elif arg.begins_with("--count="):
			count = int(arg.trim_prefix("--count="))
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	var defs: DefLibrary = DefLoader.new().load_all()
	var probe: UiParkScreen = UiParkScreen.new()
	probe.start_new(defs, defs.scenario(park_id), null)
	var slots: PackedStringArray = PackedStringArray()
	for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(probe.park, defs))):
		slots.append(str(row["slot"]))
	probe.free()
	var ok: int = 0
	var done: int = 0
	for i: int in range(from, mini(slots.size(), from + count)):
		var screen: UiParkScreen = UiParkScreen.new()
		screen.start_new(defs, defs.scenario(park_id), null)
		screen.set_speed(0)
		screen._place_design(slots[i])
		var tool: DesignTool = screen.tools.designing
		tool.finish_search()
		tool.finish_look()
		var line: String = "%d %s" % [i, tool.design.name]
		if not bool(screen.tools.info()["can_confirm"]):
			line += ": DOES NOT FIT: %s" % str(screen.tools.info()["text"])
		else:
			screen.tool_bar.confirm_pressed.emit()
			var id: int = screen._open_after_design
			screen._open_after_design = 0
			screen._ready_auto = false
			screen.tools.close_tool()
			screen.ready_way.finish(screen, id, false)
			var ride: Ride = screen.park.rides.ride(id)
			var ticks: int = 0
			var began: int = Time.get_ticks_msec()
			while ride.state != Ride.State.OPEN and ticks < MAX_TICKS and ride.track.test_state != TrackRide.TestState.FAILED:
				screen.park.tick()
				ticks += 1
			line += ": %s after %d ticks, %d ms. joined %s. %s" % [str(ride.state), ticks, Time.get_ticks_msec() - began, str(screen.ready_way.last["joined"]), ride.test_fail]
			if ride.state == Ride.State.OPEN:
				ok += 1
		done += 1
		print(line)
		screen.free()
	print("ready all: %d of %d opened" % [ok, done])
	quit(0)
