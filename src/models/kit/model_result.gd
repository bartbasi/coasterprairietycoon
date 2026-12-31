# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ModelResult
extends RefCounted
## What a mesh builder returns (ARCHITECTURE 9.1). Origin at the center of the
## footprint on the ground, front facing +Z (south) at rotation 0.
##
## Animators, written by the builders and read by the renderer:
##   spin:  turns about "axis" at "speed" radians per second at full ride speed.
##   swing: rocks about "axis", peak angle "amount" radians, "speed" cycles per
##          second at full ride speed.
##   bob:   moves along "axis" by "amount" meters each way, "speed" cycles per
##          second.
##   lift:  moves along "axis" from 0 to "amount" meters over one ride cycle.
##   slide: moves along "axis" by "amount" meters each way, "speed" cycles per
##          second.
##   tilt:  turns about "axis" from 0 to "amount" radians with ease in and
##          out, holds, and comes back to 0 within the ride's run. "speed" is
##          the share of the run it takes to rise (default 0.25); "phase"
##          (0 to 1) starts it a little later.
##   loop:  a swing about "axis" at "speed" cycles per second that grows with
##          the run until it goes over the top, turns "amount" full circles
##          (negative: the other way), then calms down to rest at the end.
##   phase: offset in cycles, 0 to 1. A negative "speed" turns the other way.
##          On "drop" and "launch" parts it is the share of one lift and
##          fall the tower starts later (it waits down at the platform, and
##          is down again when the run ends), so two towers can take turns.
##   idle:  optional, 0 to 1 (default 0), on spin, swing, bob and slide parts:
##          the share of the movement that goes on while the ride is open and
##          waits, loads or unloads (a spin at that share of its speed, a
##          swing, bob or slide at that share of its amount). Over a run it
##          goes from that share up to full and back, without a jump. Nothing
##          idles while the ride is closed (it eases to rest) or broken down,
##          and a part that carries a seat, itself or through a child, never
##          idles whatever the key says. Rides off screen stay still.
##
## Frames: a part's mesh is built around its own pivot. "pivot" is in the parent
## part's space, or in model space when "parent" is -1. "axis" is in the part's
## own pivot space. A parent always has a lower index than its children. A seat
## "xf" is in its part's space. The rider sits at its origin and looks along -Z
## with +Y up.

var mesh: ArrayMesh
## Moving parts: {"mesh": ArrayMesh, "pivot": Transform3D, "parent": int
## (index of another part, or -1), "anim": "spin" | "swing" | "bob" | "lift" |
## "slide" | "drop" | "launch" | "tilt" | "loop" | "release" | "open" | "burst", "axis": Vector3, "speed": float, "amount": float,
## "phase": float}. "lift" rises "amount" meters along "axis" with the run's
## ease in and out (an observation cabin). "drop" climbs slowly, waits, then
## falls freely and brakes (a drop tower). "launch" fires up, bounces and
## settles (a launch tower). Both use "amount" as the height in meters.
var parts: Array[Dictionary] = []
## Where riders sit: {"part": int or -1, "xf": Transform3D}
var seats: Array[Dictionary] = []
var lights: Array[Vector3] = []
var triangles: int = 0
## Extras drawn only when a ride or stall has them (FEATURES F4 and F8):
## name -> {"mesh": ArrayMesh, "parts": Array[Dictionary] in the same form
## as parts}. Names: "bulbs", "show_<kind>", "padded", "jets", and for stalls
## "hatch2", which also has "server_xf": Transform3D (where the second
## server stands). The plain model never includes them. Paint applies to
## them as to the rest; far out the view may leave them out.
var extras: Dictionary[String, Dictionary] = {}
## The own color's luminance per paint slot (MeshKit.paint_from()), 0 for a
## slot the model does not have. ModelCache fills it from the meshes.
var paint_lum: Vector4 = Vector4.ZERO


## True when the player can recolor some part of the model.
func painted() -> bool:
	return paint_lum != Vector4.ZERO


## Takes paint_lum from the meshes built with MeshKit (each mesh carries the
## slots its kit painted). Called by ModelCache when it keeps a model.
func gather_paint() -> void:
	var meshes: Array[ArrayMesh] = [mesh]
	for part: Dictionary in parts:
		var pm: ArrayMesh = part.get("mesh") as ArrayMesh
		if pm != null:
			meshes.append(pm)
	for name: String in extras:
		var e: Dictionary = extras[name]
		if e.get("mesh") is ArrayMesh:
			meshes.append(e["mesh"] as ArrayMesh)
		for part: Variant in e.get("parts", []):
			if part is Dictionary and (part as Dictionary).get("mesh") is ArrayMesh:
				meshes.append((part as Dictionary)["mesh"] as ArrayMesh)
	for m: ArrayMesh in meshes:
		if m == null or not m.has_meta("paint_lum"):
			continue
		var l: Vector4 = m.get_meta("paint_lum")
		for k: int in 4:
			if l[k] > 0.0 and paint_lum[k] <= 0.0:
				paint_lum[k] = l[k]
