# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiShowFrame
extends RefCounted
## Where the park camera looks while a show is edited or previewed: the launch
## pads low in the free part of the screen, and every burst of the show above
## them, the highest one with its radius under the top edge. Pure math on a
## camera rig, so a test can check it without a window.

## Draw size of a burst, as FireworksView.launch() works it out.
const SIZE_SCALE: float = 1.6
const SIZE_ADD: float = 4.0
## A burst shown with no show to look at: a mid burst.
const SAMPLE_HEIGHT_M: float = 40.0
const SAMPLE_SIZE: float = 9.0


## The radius in meters a burst is drawn with.
static func radius_of(size: float) -> float:
	return clampf(size * SIZE_SCALE + SIZE_ADD, 4.0, 64.0)


## Every burst of a show: [{"pos": Vector3, "radius": float}]. A fountain
## sprays from the ground, so it counts as its own radius on the ground.
static func bursts_of(park: Park, slot: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fw: Fireworks = park.day_night.fireworks
	var s: Fireworks.Show = fw.show_at(slot)
	if s == null:
		return out
	for c: Dictionary in s.cues:
		var launch: Dictionary = Fireworks.cue_launch(park, slot, c, 0)
		if launch.is_empty() or not (launch.get("pos") is Vector3):
			continue
		out.append({"pos": launch["pos"], "radius": radius_of(float(launch.get("size", 9.0)))})
	return out


## One sample burst above each pad, for when there is nothing to preview.
static func sample_bursts(pads: Array[Vector3]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Vector3 in pads:
		out.append({"pos": p + Vector3(0.0, SAMPLE_HEIGHT_M, 0.0), "radius": radius_of(SAMPLE_SIZE)})
	return out


## The screen box the pads (with a pin of pin_px above each) and the bursts
## take with the rig as it is now. Only the bursts' top and sides count by
## their full radius when full is true.
static func extent(rig: CameraRig, pads: Array[Vector3], bursts: Array[Dictionary], pin_px: float, full: bool) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	var ppm: float = rig.px_per_meter()
	for p: Vector3 in pads:
		var s: Vector2 = rig.to_screen(p)
		low = Vector2(minf(low.x, s.x), minf(low.y, s.y - pin_px))
		high = Vector2(maxf(high.x, s.x), maxf(high.y, s.y))
	for b: Dictionary in bursts:
		var c: Vector2 = rig.to_screen(b["pos"] as Vector3)
		var r: float = float(b["radius"]) * ppm
		var rx: float = r if full else 0.0
		low = Vector2(minf(low.x, c.x - rx), minf(low.y, c.y - r))
		high = Vector2(maxf(high.x, c.x + rx), maxf(high.y, c.y))
	return Rect2(low, high - low)


## Zooms and moves the rig so the pads and bursts sit inside area (screen
## pixels of the rig's viewport), the box pinned to the bottom edge and
## centered across. margin is kept clear all round. Returns true when
## everything fits; when it does not, the rig is left at its widest zoom.
static func fit(rig: CameraRig, area: Rect2, pads: Array[Vector3], bursts: Array[Dictionary], margin: float, pin_px: float) -> bool:
	if pads.is_empty() or area.size.x <= margin * 2.0 or area.size.y <= margin * 2.0:
		return false
	var low: Vector3 = Vector3(INF, INF, INF)
	var high: Vector3 = Vector3(-INF, -INF, -INF)
	for p: Vector3 in pads:
		low = Vector3(minf(low.x, p.x), minf(low.y, p.y), minf(low.z, p.z))
		high = Vector3(maxf(high.x, p.x), maxf(high.y, p.y), maxf(high.z, p.z))
	var mid: Vector3 = (low + high) * 0.5
	var want: Vector2 = area.size - Vector2.ONE * margin * 2.0
	# The largest zoom where the bursts fit whole; else where their tops and
	# centers fit; else the widest the rig goes.
	var whole: bool = _largest_zoom(rig, mid, pads, bursts, pin_px, want, true)
	if not whole:
		_largest_zoom(rig, mid, pads, bursts, pin_px, want, false)
	# Settle on the zoom found and move the box to the bottom, centered.
	for pass_index: int in 2:
		var box2: Rect2 = extent(rig, pads, bursts, pin_px, whole)
		var target: Vector2 = Vector2(area.get_center().x - box2.size.x * 0.5, area.end.y - margin - box2.size.y)
		var shift: Vector2 = target - box2.position
		if shift.length() < 0.5:
			break
		var at: Vector2 = rig.to_screen(mid)
		var off: Vector3 = rig.ground_point(at, mid.y) - rig.ground_point(at + shift, mid.y)
		rig.focus_on(rig.focus + off, true)
	var final_box: Rect2 = extent(rig, pads, bursts, pin_px, whole)
	var inside: Rect2 = area.grow(-margin + 1.0)
	return inside.encloses(final_box)


## Sets the largest zoom (from 56 down) where the box fits want. When none
## does, the rig stays at its widest zoom and this returns false.
static func _largest_zoom(rig: CameraRig, mid: Vector3, pads: Array[Vector3], bursts: Array[Dictionary], pin_px: float, want: Vector2, full: bool) -> bool:
	var zoom: float = 56.0
	for i: int in 40:
		rig.set_zoom(zoom)
		rig.focus_on(mid, true)
		var box: Rect2 = extent(rig, pads, bursts, pin_px, full)
		if box.size.x <= want.x and box.size.y <= want.y:
			return true
		if zoom <= CameraRig.ZOOM_MIN:
			return false
		zoom = maxf(CameraRig.ZOOM_MIN, zoom * 0.92)
	return false
