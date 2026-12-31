# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## QA, ninth round. Places every ready made design the park may build, one on a
## fresh park each, on the first spot of the owned land where it fits (scenery
## cleared the way a patient player does, as design_fit.gd does), runs the
## ride's test and prints the stored excitement, the tested one and the cash it
## cost. Nothing is faked: the game's own commands place and test it.
##
##   BATCH_OFF=1 bash scripts/cpu.sh 900 --headless --path . --script res://tools/soak/ninth_designs.gd -- --scenario=s03_pinecone_hollow [--only=name] [--all]
##
## --all also tries designs of rides the park has not got (not built by the
## game in that park; for the sandbox view). Default: only what the park offers.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")


func _init() -> void:
	var scenario: String = "s03_pinecone_hollow"
	var only: String = ""
	var all: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			only = arg.get_slice("=", 1)
		elif arg == "--all":
			all = true
	var probe: Park = ParkSetup.new_park(1, scenario)
	var ids: Array[String] = []
	for id: String in probe.defs.design_ids():
		if only != "" and not id.contains(only):
			continue
		var d: TrackDesign = probe.defs.designs.get(id)
		if d != null and (all or d.availability(probe).is_empty()):
			ids.append(id)
	print("%s: %d designs, start cash $%d loan $%d max loan $%d" % [scenario, ids.size(), probe.finance.cash / 100, probe.finance.loan / 100, probe.finance.max_loan / 100])
	for id: String in ids:
		print(_one(scenario, id))
	quit(0)


func _one(scenario: String, id: String) -> String:
	var park: Park = ParkSetup.new_park(1, scenario)
	var design: TrackDesign = park.defs.designs.get(id)
	var w: World = park.world
	var owned: Array[Vector2i] = []
	for y: int in w.height:
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)):
				owned.append(Vector2i(x, y))
	var bot: RefCounted = PlayBot.new()
	bot._clear_tiles(park, owned, 14)
	var cash0: int = park.finance.cash
	var step: int = 3
	for i: int in range(0, owned.size(), step):
		var at: Vector2i = owned[i]
		for rot: int in 4:
			for z: int in [w.tile_top(at), w.tile_low(at)]:
				var checked: CommandResult = DesignArea.check_design(park, design, at.x, at.y, z, rot)
				if not checked.ok:
					continue
				var placed: CommandResult = park.execute(DesignArea.design_place(design.to_dict(), at.x, at.y, z, rot))
				if not placed.ok:
					continue
				var rid: int = int(placed.data.get("id", 0))
				var r: Ride = park.rides.ride(rid)
				if r == null:
					continue
				var cost: int = cash0 - park.finance.cash
				ParkSetup.run_ticks(park, 1)
				var stored: int = r.excitement
				park.execute(RideArea.ride_test(rid, true))
				var ticks: int = 0
				while r.state == Ride.State.TESTING and ticks < 12000:
					ParkSetup.run_ticks(park, 20)
					ticks += 20
				return "%-40s %-18s stored E %.2f, tested E %.2f I %.2f N %.2f (%s, %d ticks), placed cost $%d, length %d m, pieces %d, at %s rot %d" % [id, design.ride, design.excitement / 100.0, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, "passed" if r.track.test_state == TrackRide.TestState.PASSED else "test " + str(r.track.test_state) + " " + r.test_fail, ticks, cost / 100, int(design.stats.get("length", 0)) / 100, r.track.segments.size(), str(at), rot]
	return "%-40s %-18s stored E %.2f, NO SPOT on owned land (start cash $%d)" % [id, design.ride, design.excitement / 100.0, cash0 / 100]
