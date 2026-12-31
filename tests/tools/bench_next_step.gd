# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## What one read of the next step list costs in a saved park, warm and the first
## search after a change. Run: godot --headless --path . --script res://tests/tools/bench_next_step.gd -- <save.json>
## (not a test: it needs a save file).


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var lib: DefLibrary = DefLoader.new().load_all()
	for path: String in args:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var park: Park = SaveStore.park_from_dict(data as Dictionary, lib) if data is Dictionary else null
		if park == null:
			print("BENCH could not load ", path)
			continue
		park.finance.cash = maxi(park.finance.cash, 50_000_000)
		print("BENCH ", path.get_file(), ": rides ", park.rides.ids.size(), " stalls ", park.stalls.ids.size(), " guests ", park.guests.ids.size())
		var open_count: int = 0
		for id: int in park.rides.ids:
			if Objectives.is_open(park.rides.ride(id)):
				open_count += 1
		var guests: int = park.guests.ids.size()
		for round_name: String in ["cold", "warm", "warm", "after change", "warm"]:
			if round_name == "after change":
				park.world.land_version += 1
			var t0: int = Time.get_ticks_usec()
			var list: Array[Dictionary] = NextStep.idle_steps(park, open_count, guests)
			var us: int = Time.get_ticks_usec() - t0
			var ids: PackedStringArray = PackedStringArray()
			for s: Dictionary in list:
				ids.append(str(s["id"]))
			print("BENCH   idle_steps %s: %.2f ms, steps %s, checks so far %d" % [round_name, float(us) / 1000.0, ",".join(ids), NextStep.fit_checks])
		# The worst first search: nothing fits (a probe that does the check and says no).
		NextStep.fit_probe = func(p: Park, id: String, t: Vector2i) -> bool:
			p.check(RideArea.ride_place(id, t.x, t.y, 0))
			return false
		park.world.land_version += 1
		var reads: int = 0
		var worst: float = 0.0
		var total: float = 0.0
		var before: int = NextStep.fit_checks
		while reads < 50:
			var t1: int = Time.get_ticks_usec()
			NextStep.suggest_ride(park)
			var ms: float = float(Time.get_ticks_usec() - t1) / 1000.0
			worst = maxf(worst, ms)
			total += ms
			reads += 1
			if NextStep.fit_checks == before + 0 and reads > 1:
				break
			before = NextStep.fit_checks
		print("BENCH   nothing fits: %d reads, worst read %.2f ms, whole search %.2f ms" % [reads, worst, total])
		NextStep.fit_probe = Callable()
	quit(0)
