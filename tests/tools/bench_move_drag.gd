# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## How long the move tool's work takes in one frame while a finger drags a
## long coaster's ghost (UX 5.11): the check of the tile under the finger and
## the ghost of it. Not a test: prints the worst and the mean frame per
## design. From the repo root:
##     BATCH_OFF=1 bash scripts/cpu.sh 300 --path . --script res://tests/tools/bench_move_drag.gd
## The designs are the four of tests/render/coaster_park.gd and the design
## with the most pieces.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const DESIGNS: PackedStringArray = ["wooden_coaster_old_oak_rumbler", "mine_train_rusty_pick_run",
	"hyper_coaster_skyline_strider", "looping_coaster_hoop_parade"]
const LIMIT_US: int = 25000


func _initialize() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array[String] = []
	ids.append_array(DESIGNS)
	var most: int = 0
	var longest: String = ""
	for id: String in lib.designs.keys():
		var d: TrackDesign = lib.designs[id]
		if d.piece_count() > most:
			most = d.piece_count()
			longest = id
	if not ids.has(longest):
		ids.append(longest)
	var over: int = 0
	for id: String in ids:
		over += _drag(id)
	print("MOVE BENCH: %d frames over %d ms" % [over, LIMIT_US / 1000])
	quit(0 if over == 0 else 1)


## Drags the ghost of one design 40 tiles there and back. Returns the frames
## over the limit.
func _drag(id: String) -> int:
	var p: Park = Fx.park(160, 12)
	var d: TrackDesign = p.defs.designs[id]
	var res: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 70, 70, 12, 0))
	if not res.ok:
		print("%s: not placed (%s)" % [id, res.error])
		return 0
	var r: Ride = p.rides.ride(int(res.data["id"]))
	# A second one on the way, so half the drag meets a refusal, some of them
	# at the last pieces (the slowest check, and its ghost made apart).
	var other: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), 46, 82, 12, 0))
	if not other.ok:
		print("%s: no second one (%s)" % [id, other.error])
	var refused: int = 0
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	host.start_move(r.id)
	var tool: MoveTool = host.designing as MoveTool
	var here: Vector2i = tool._tile
	var worst: int = 0
	var total: int = 0
	var frames: int = 0
	var over: int = 0
	tool.drag_start(rig.at(here))
	for k: int in 80:
		var step: int = k if k < 40 else 80 - k
		tool.drag_move(rig.at(here + Vector2i(-step, int(step / 3.0))))
		var t0: int = Time.get_ticks_usec()
		rig.advance(16)
		var took: int = Time.get_ticks_usec() - t0
		worst = maxi(worst, took)
		total += took
		frames += 1
		if took > LIMIT_US:
			over += 1
		if tool.result() != null and not tool.result().ok:
			refused += 1
	tool.drag_end(rig.at(here))
	print("%s: %d pieces, %d checks, %d refused, %d ghosts made from its pieces, worst frame %.1f ms, mean %.1f ms" % [id, r.track.segments.size(),
		tool.checks_run, refused, tool.ghosts_made, worst / 1000.0, total / 1000.0 / frames])
	host.close_tool()
	rig.free_all()
	return over
