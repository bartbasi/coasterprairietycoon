# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The colors a player must tell apart at a glance stay apart for people
## with the three common kinds of color blindness: queue carpet, path
## paving, water and lawn. Simulated with full strength matrices in linear
## light (Machado and others, 2009), compared in OKLab.

const SIMS: Dictionary = {
	"normal": [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
	"protanopia": [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
	"deuteranopia": [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],
	"tritanopia": [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)],
}


func test_queue_path_water_and_lawn_stay_apart_in_color_blindness() -> void:
	# The queue carpet against everything round it, and paths against the
	# lawn. Paths against water are told apart by more than color (the water
	# moves and has a foam line), so that pair is not judged here.
	var pairs: Array[Array] = [
		["queue", "paving"], ["queue", "water_shallow"], ["queue", "water_deep"],
		["queue", "grass_a"], ["queue", "grass_b"],
		["paving", "grass_a"], ["paving", "grass_b"],
	]
	for sim: String in SIMS:
		for pair: Array in pairs:
			var a: Vector3 = _oklab(_sim(ModelStyle.lin(str(pair[0])), sim))
			var b: Vector3 = _oklab(_sim(ModelStyle.lin(str(pair[1])), sim))
			assert_true(a.distance_to(b) >= 0.12, "%s and %s are %.3f apart for %s" % [pair[0], pair[1], a.distance_to(b), sim])


func test_queue_is_never_the_path_or_the_water() -> void:
	assert_ne(ModelStyle.lin("queue"), ModelStyle.lin("paving"))
	assert_ne(ModelStyle.lin("queue"), ModelStyle.lin("water_shallow"))


func _sim(c: Color, sim: String) -> Vector3:
	var m: Array = SIMS[sim]
	var v: Vector3 = Vector3(c.r, c.g, c.b)
	return Vector3(clampf((m[0] as Vector3).dot(v), 0.0, 1.0), clampf((m[1] as Vector3).dot(v), 0.0, 1.0), clampf((m[2] as Vector3).dot(v), 0.0, 1.0))


## Linear sRGB to OKLab.
func _oklab(c: Vector3) -> Vector3:
	var l: float = 0.4122214708 * c.x + 0.5363325363 * c.y + 0.0514459929 * c.z
	var m: float = 0.2119034982 * c.x + 0.6806995451 * c.y + 0.1073969566 * c.z
	var s: float = 0.0883024619 * c.x + 0.2817188376 * c.y + 0.6299787005 * c.z
	var l3: float = pow(maxf(l, 0.0), 1.0 / 3.0)
	var m3: float = pow(maxf(m, 0.0), 1.0 / 3.0)
	var s3: float = pow(maxf(s, 0.0), 1.0 / 3.0)
	return Vector3(
		0.2104542553 * l3 + 0.7936177850 * m3 - 0.0040720468 * s3,
		1.9779984951 * l3 - 2.4285922050 * m3 + 0.4505937099 * s3,
		0.0259040371 * l3 + 0.7827717662 * m3 - 0.8086757660 * s3)
