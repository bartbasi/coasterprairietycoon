# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Times saving and loading a park with many guests (brief section 6: under 3
## seconds for 2,000 guests). Loads a park a soak run saved, lets guests in at
## the gate the way tools/bench/bench_sim.gd does (at most 2 a tick, up to the
## target) and plays on a game day, then saves, loads, compares the hashes and
## prints the times and the size of the file. Does the same at a few smaller
## guest numbers on the way up.
##
##   bash scripts/cpu.sh 300 --path . --script res://tools/soak/save_load_time.gd -- --folder=qa_soak_sandbox_meadow_11 --slot=qa_long_11 --guests=2000
##
## Guests are added by the bench's own hook (GuestStore._spawn), not by a
## player command, because a bot park rarely holds 2,000 guests.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const STEPS: PackedInt32Array = [250, 500, 1000, 1500, 2000]


func _init() -> void:
	var folder: String = ""
	var slot: String = ""
	var target: int = 2000
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			folder = arg.get_slice("=", 1)
		elif arg.begins_with("--slot="):
			slot = arg.get_slice("=", 1)
		elif arg.begins_with("--guests="):
			target = int(arg.get_slice("=", 1))
	SaveStore.use_dev_folder(folder)
	var park: Park = SaveStore.load_park(slot, ParkSetup.library())
	if park == null:
		print("could not load: ", SaveStore.last_error)
		quit(2)
		return
	print("start: tick %d, %d guests, %d rides, %d stalls, %d staff" % [park.clock.tick, park.guests.in_park, park.rides.ids.size(), park.stalls.ids.size(), park.staff.ids.size()])
	var worst: float = 0.0
	for step: int in STEPS:
		if step > target:
			break
		var started: int = Time.get_ticks_msec()
		var ticks: int = 0
		while (park.guests.in_park < step or ticks < 600) and ticks < 9000:
			_top_up(park, step)
			park.tick()
			park.events.drain()
			ticks += 1
		var w: float = _measure(park, step, ticks, float(Time.get_ticks_msec() - started) / 1000.0)
		worst = maxf(worst, w)
	print("RESULT worst save or load time %.2f s (budget 3 s) at up to %d guests" % [worst, park.guests.in_park])
	quit(0 if worst <= 3.0 else 1)


## At most 2 arrivals a tick while the guests inside and still walking in are under the target.
func _top_up(park: Park, target: int) -> void:
	var store: GuestStore = park.guests
	var coming: int = 0
	for id: int in store.ids:
		if store.by_id[id].state == Guest.State.ARRIVING:
			coming += 1
	for i: int in 2:
		if store.in_park + coming >= target:
			return
		store._spawn(park, park.clock.tick)
		coming += 1


func _measure(park: Park, step: int, ticks: int, fill_s: float) -> float:
	var t0: int = Time.get_ticks_usec()
	var problem: String = SaveStore.save_park(park, "qa_timing")
	var save_s: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	if problem != "":
		print("save failed: ", problem)
		return 99.0
	var kb: int = FileAccess.get_file_as_bytes(SaveStore.PARKS_DIR.path_join("qa_timing.json")).size() / 1024
	var t1: int = Time.get_ticks_usec()
	var loaded: Park = SaveStore.load_park("qa_timing", ParkSetup.library())
	var load_s: float = float(Time.get_ticks_usec() - t1) / 1000000.0
	var same: String = "load failed"
	if loaded != null:
		same = "hashes equal" if SaveStore.state_hash(park) == SaveStore.state_hash(loaded) else "HASHES DIFFER"
	print("%4d guests wanted, %4d inside (%d ticks, %.0f s to fill): save %.2f s, load %.2f s, file %d KB, %s" % [step, park.guests.in_park, ticks, fill_s, save_s, load_s, kb, same])
	SaveStore.delete_park("qa_timing")
	return maxf(save_s, load_s)
