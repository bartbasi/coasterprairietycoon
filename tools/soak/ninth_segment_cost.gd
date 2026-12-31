# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## QA, ninth round. What one piece of track costs to build as a mesh, and in which part. Places a ready
## made coaster in a park (the sim only), then times TrackLooks.build_segment for every piece in four
## ways, the way TrackView._work_now builds a new ride on the main thread: the piece as drawn (rails,
## bed and supports), bare (no bed and no supports), the shadow copy (lean), and the two rough copies
## TrackFar makes for far zoom. Prints the mean per piece and the total for the ride, best of 3 passes.
## The mesh arrays only: no scene, so the merge into chunks and the upload are not in it.
##
##   BATCH_OFF=1 bash scripts/cpu.sh 600 --headless --path . --script res://tools/soak/ninth_segment_cost.gd -- --words=Larch,Timber,Hay

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackFar = preload("res://src/models/trains/track_far.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")


func _init() -> void:
	var words: PackedStringArray = PackedStringArray(["Larch", "Timber", "Hay"])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--words="):
			words = arg.get_slice("=", 1).split(",")
	for word: String in words:
		_one(word.to_lower())
	quit(0)


func _one(word: String) -> void:
	var park: Park = ParkSetup.new_park(1, "sandbox_meadow")
	park.finance.cash += 100000000
	var design: TrackDesign = null
	var design_id: String = ""
	for id: String in park.defs.design_ids():
		if id.contains(word):
			design_id = id
			design = park.defs.designs.get(id)
	if design == null:
		print("SC| no design with %s" % word)
		return
	var w: World = park.world
	var owned: Array[Vector2i] = []
	for y: int in w.height:
		for x: int in w.width:
			if w.is_owned(Vector2i(x, y)):
				owned.append(Vector2i(x, y))
	var bot: RefCounted = PlayBot.new()
	bot._clear_tiles(park, owned, 14)
	var ride: Ride = null
	for i: int in range(0, owned.size(), 3):
		var at: Vector2i = owned[i]
		for rot: int in 4:
			if DesignArea.check_design(park, design, at.x, at.y, w.tile_low(at), rot).ok:
				var placed: CommandResult = park.execute(DesignArea.design_place(design.to_dict(), at.x, at.y, w.tile_low(at), rot))
				if placed.ok:
					ride = park.rides.ride(int(placed.data.get("id", 0)))
					break
		if ride != null:
			break
	if ride == null:
		print("SC| %s: no spot" % design_id)
		return
	var def: RideDef = ride.track.def if ride.track.def != null else ride.def
	var look: Dictionary = Looks.resolve_ride(def, ride.train_look)
	var bold: bool = TrackFar.handles(look)
	var n: int = ride.track.segments.size()
	var best: Array[float] = [1e9, 1e9, 1e9, 1e9, 1e9]
	var verts: int = 0
	for pass_no: int in 3:
		var t: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
		verts = 0
		for seg: TrackSegment in ride.track.segments:
			if seg.flags & TrackSegment.FLAG_STATION != 0:
				continue
			var a: int = Time.get_ticks_usec()
			var drawn: Array = TrackLooks.build_segment(seg, look, w)
			var b: int = Time.get_ticks_usec()
			TrackLooks.build_segment(seg, look, w, true)
			var c: int = Time.get_ticks_usec()
			TrackLooks.build_segment(seg, look, w, false, true)
			var d: int = Time.get_ticks_usec()
			var far_kits: Array = []
			if bold:
				far_kits.append(TrackFar.build(seg, look, w, TrackFar.MID))
				far_kits.append(TrackFar.build(seg, look, w, TrackFar.FAR))
			var e: int = Time.get_ticks_usec()
			# TrackView._mark_parts(): what the game also does inside the same lap.
			for kit: Variant in drawn + far_kits:
				if kit is MeshKit:
					verts += (kit as MeshKit).cols.size()
					TrackPaint.mark_track(kit as MeshKit, look)
			var f: int = Time.get_ticks_usec()
			t[0] += float(b - a) / 1000.0
			t[1] += float(c - b) / 1000.0
			t[2] += float(d - c) / 1000.0
			t[3] += float(e - d) / 1000.0
			t[4] += float(f - e) / 1000.0
		for k: int in 5:
			best[k] = minf(best[k], t[k])
	print("SC| %s: %d pieces, look '%s', bold copies %s | as drawn %.0f ms (%.1f per piece), bare (no bed, no supports) %.0f ms (%.1f per piece), shadow copy %.0f ms (%.1f per piece), mid and far copies %.0f ms (%.1f per piece), TrackPaint.mark_track of all those kits %.0f ms (%.1f per piece, %d vertices)" % [
		design_id, n, str(look.get("track", "")), str(bold), best[0], best[0] / float(n), best[1], best[1] / float(n), best[2], best[2] / float(n), best[3], best[3] / float(n), best[4], best[4] / float(n), verts])
