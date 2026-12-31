# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Plays a campaign park with the prospering bot for some game years, runs on to the middle of a
## night, and writes the park as save JSON, for the tenth QA round to open by finger.
##
##   BATCH_OFF=1 bash scripts/cpu.sh 1500 --headless --path . --script res://tools/soak/tenth_park.gd -- --scenario=sandbox_meadow --months=24 --out=<file.json>
##
## Prints TP| lines: rides, stalls, guests, cash, rating and the arrivals each month.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const ProsperBot: GDScript = preload("res://tools/bot/prosper_bot.gd")
const MONTH: int = SimClock.TICKS_PER_MONTH


func _init() -> void:
	var scenario: String = "sandbox_meadow"
	var months: int = 24
	var out: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--months="):
			months = int(arg.get_slice("=", 1))
		elif arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	SaveStore.use_dev_folder("qa_tenth_park")
	var park: Park = ParkSetup.new_park(1, scenario)
	if park == null:
		print("TP| could not start %s" % scenario)
		quit(2)
		return
	var bot: RefCounted = ProsperBot.new()
	bot.park_seed = 1
	var end: int = park.clock.tick + months * MONTH
	var t0: int = Time.get_ticks_msec()
	while park.clock.tick < end:
		bot.act(park)
		park.tick()
		if park.clock.tick % SimClock.TICKS_PER_DAY == 0:
			park.events.drain()
		if park.clock.tick % MONTH == 0:
			print("TP| month %d: rides %d, stalls %d, guests %d, cash %d, rating %d, %d s" % [park.clock.month_count(), park.rides.ids.size(), park.stalls.ids.size(), park.guests.in_park, park.finance.cash, park.rating.value, (Time.get_ticks_msec() - t0) / 1000])
		if park.scenario.outcome != ScenarioState.Outcome.PLAYING:
			print("TP| outcome %d at month %d" % [int(park.scenario.outcome), park.clock.month_count()])
			break
	# On into the middle of a night, with no bot.
	var guard: int = 0
	while park.clock.tick % DayNight.CYCLE_TICKS != 8800 and guard < DayNight.CYCLE_TICKS:
		park.tick()
		guard += 1
	park.events.drain()
	print("TP| saved at tick %d, phase %s" % [park.clock.tick, DayNight.phase_name(DayNight.phase_at(park.clock.tick))])
	if out != "":
		var f: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(SaveStore.park_to_dict(park)))
		f.close()
		print("TP| written %s" % out)
	quit(0)
