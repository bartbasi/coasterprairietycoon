# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCoasterArt
extends RefCounted
## A painted picture for each coaster type, drawn in code on any CanvasItem.
## Each type has its own track color, a profile (hills, a tall drop, hairpins)
## and one feature that says what it is: a loop, a coil, a roll, a launch
## arrow, water. The coaster cards and the build menu use it.

const FALLBACK: Dictionary = {"color": Color("f0353f"), "hills": 3.0, "amp": 0.5, "feature": ""}

## id: {"color", "hills" (humps), "amp" (0 to 1 of the height), "feature"}.
const LOOKS: Dictionary = {
	"junior_coaster": {"color": Color("ffb800"), "hills": 3.0, "amp": 0.28, "feature": ""},
	"mine_train": {"color": Color("a8642a"), "hills": 3.0, "amp": 0.4, "feature": "rocks"},
	"wooden_coaster": {"color": Color("c98a4b"), "hills": 2.0, "amp": 0.78, "feature": "lattice"},
	"looping_coaster": {"color": Color("e8323c"), "hills": 2.0, "amp": 0.55, "feature": "loop"},
	"corkscrew_coaster": {"color": Color("8450e6"), "hills": 2.0, "amp": 0.5, "feature": "coil"},
	"water_coaster": {"color": Color("12b5b0"), "hills": 3.0, "amp": 0.4, "feature": "water"},
	"bobsled_coaster": {"color": Color("2b8be3"), "hills": 3.0, "amp": 0.4, "feature": "banked"},
	"wild_mouse": {"color": Color("ff7a1a"), "hills": 0.0, "amp": 0.5, "feature": "zigzag"},
	"spinning_coaster": {"color": Color("e83e9c"), "hills": 2.0, "amp": 0.35, "feature": "spin"},
	"suspended_coaster": {"color": Color("3d9a5a"), "hills": 2.0, "amp": 0.5, "feature": "hang"},
	"inverted_coaster": {"color": Color("d4322f"), "hills": 2.0, "amp": 0.5, "feature": "hang_loop"},
	"standup_coaster": {"color": Color("2b5be3"), "hills": 2.0, "amp": 0.55, "feature": "loop"},
	"flying_coaster": {"color": Color("12a8c8"), "hills": 2.0, "amp": 0.5, "feature": "roll"},
	"outrider_coaster": {"color": Color("e0a010"), "hills": 2.0, "amp": 0.55, "feature": "roll"},
	"vertical_drop_coaster": {"color": Color("c2452d"), "hills": 1.0, "amp": 1.0, "feature": "drop"},
	"hyper_coaster": {"color": Color("2fa04a"), "hills": 2.0, "amp": 0.95, "feature": "drop"},
	"hybrid_coaster": {"color": Color("7a4ad8"), "hills": 2.0, "amp": 0.8, "feature": "roll"},
	"launched_coaster": {"color": Color("ff4a1a"), "hills": 0.0, "amp": 0.95, "feature": "launch"},
	"bamboo_rapids": {"color": Color("3d9a5a"), "hills": 3.0, "amp": 0.3, "feature": "water"},
	"dragon_family": {"color": Color("2fa04a"), "hills": 4.0, "amp": 0.3, "feature": ""},
	"sidecar_coaster": {"color": Color("ff7a1a"), "hills": 1.0, "amp": 0.5, "feature": "launch"},
	"soapbox_derby": {"color": Color("c98a4b"), "hills": 2.0, "amp": 0.5, "feature": "banked"},
	"steeple_chase": {"color": Color("a8642a"), "hills": 4.0, "amp": 0.25, "feature": ""},
	"swing_boats": {"color": Color("2b8be3"), "hills": 2.0, "amp": 0.45, "feature": "hang"},
	"toboggan_run": {"color": Color("8fb4d8"), "hills": 3.0, "amp": 0.4, "feature": "banked"},
	"treetop_cycles": {"color": Color("12a8c8"), "hills": 2.0, "amp": 0.3, "feature": "hang"},
	"floorless_coaster": {"color": Color("12a8c8"), "hills": 2.0, "amp": 0.6, "feature": "roll"},
	"blade_coaster": {"color": Color("8450e6"), "hills": 3.0, "amp": 0.55, "feature": "zigzag"},
	"superbike_coaster": {"color": Color("e8323c"), "hills": 1.0, "amp": 0.45, "feature": "launch"},
	"pipeline_coaster": {"color": Color("5b6fa8"), "hills": 2.0, "amp": 0.5, "feature": "coil"},
	"twin_spike": {"color": Color("ff4a1a"), "hills": 1.0, "amp": 0.9, "feature": "launch"},
	"trapdoor_coaster": {"color": Color("3d9a5a"), "hills": 1.0, "amp": 0.9, "feature": "drop"},
	"somersault_coaster": {"color": Color("e83e9c"), "hills": 2.0, "amp": 0.5, "feature": "spin"},
	"storm_launch": {"color": Color("2b5be3"), "hills": 1.0, "amp": 0.85, "feature": "launch"},
	"backwards_coaster": {"color": Color("d4322f"), "hills": 2.0, "amp": 0.6, "feature": "loop"},
	"giga_coaster": {"color": Color("2fa04a"), "hills": 2.0, "amp": 1.0, "feature": "drop"},
	"super_hybrid": {"color": Color("a8642a"), "hills": 2.0, "amp": 0.9, "feature": "lattice"},
	"cloud_coaster": {"color": Color("2b8be3"), "hills": 1.0, "amp": 1.0, "feature": "drop"},
	# The tracked rides that are not coasters: each has its own picture.
	"go_karts": {"color": Color("e8323c"), "hills": 0.0, "amp": 0.0, "feature": "kart"},
	"car_ride": {"color": Color("e8323c"), "hills": 0.0, "amp": 0.0, "feature": "car"},
	"story_ride": {"color": Color("8450e6"), "hills": 0.0, "amp": 0.0, "feature": "story"},
	"log_flume": {"color": Color("12b5b0"), "hills": 0.0, "amp": 0.0, "feature": "flume"},
	"river_rapids": {"color": Color("3aa0f0"), "hills": 0.0, "amp": 0.0, "feature": "rapids"},
	"splash_boats": {"color": Color("1f3a8a"), "hills": 0.0, "amp": 0.0, "feature": "splash"},
	"mini_railway": {"color": Color("3d9a5a"), "hills": 0.0, "amp": 0.0, "feature": "railway"},
	"monorail": {"color": Color("f4f6fb"), "hills": 0.0, "amp": 0.0, "feature": "monorail"},
	"chairlift": {"color": Color("e8323c"), "hills": 0.0, "amp": 0.0, "feature": "chairlift"},
}

## Features drawn by _special, not as a coaster profile.
const SPECIAL: PackedStringArray = ["kart", "car", "story", "flume", "rapids", "splash", "railway", "monorail", "chairlift"]


## The look of a type. A type with no row gets a plain hilly profile in a color
## taken from its id, so two such types do not look the same.
static func look_of(id: String) -> Dictionary:
	var v: Variant = LOOKS.get(id)
	if v is Dictionary:
		return v as Dictionary
	var look: Dictionary = FALLBACK.duplicate()
	look["color"] = Color.from_hsv(float(id.hash() % 360) / 360.0, 0.72, 0.9)
	look["hills"] = 2.0 + float(id.hash() % 3)
	return look


## The track color of a type, for a small mark beside its name.
static func color_of(id: String) -> Color:
	return look_of(id)["color"] as Color


## A point on the profile. u is 0 to 1 across; the result is in the unit box
## (x across, y down) with the ground at 0.9.
static func point(look: Dictionary, u: float) -> Vector2:
	var feature: String = str(look["feature"])
	var amp: float = float(look["amp"])
	var y: float
	if feature == "zigzag":
		# Flat hairpins: the track runs back and forth between two levels.
		var tri: float = absf(fposmod(u * 3.0, 2.0) - 1.0)
		y = 0.72 - 0.34 * amp * (0.35 + 0.65 * smoothstep(0.0, 1.0, tri))
		return Vector2(0.05 + 0.9 * u, y)
	if feature == "launch":
		# Flat out of the station, then a tall top hat.
		var hat: float = smoothstep(0.38, 0.5, u) * (1.0 - smoothstep(0.5, 0.62, u))
		y = 0.74 - 0.66 * amp * hat
		return Vector2(0.05 + 0.9 * u, y)
	var hills: float = float(look["hills"])
	var hump: float = 0.5 + 0.5 * sin(u * PI * 2.0 * hills - PI * 0.5)
	var fade: float = sin(u * PI)
	y = 0.78 - 0.62 * amp * hump * (0.4 + 0.6 * fade)
	if feature == "drop":
		# One huge lift and a plunge.
		var peak: float = smoothstep(0.0, 0.42, u) * (1.0 - smoothstep(0.42, 0.55, u))
		y = 0.78 - 0.66 * amp * peak
	return Vector2(0.05 + 0.9 * u, y)


## Draws the picture inside rect. line is the track width in pixels.
static func paint(item: CanvasItem, rect: Rect2, id: String, line: float) -> void:
	var look: Dictionary = look_of(id)
	var color: Color = look["color"] as Color
	var feature: String = str(look["feature"])
	if SPECIAL.has(feature):
		_special(item, rect, feature, color, line)
		return
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 49:
		var p: Vector2 = point(look, i / 48.0)
		pts.append(rect.position + p * rect.size)
	var ground: float = rect.position.y + rect.size.y * 0.9
	if feature == "water":
		_water(item, rect)
	# Supports.
	var support: Color = Color("c98a4b") if feature == "lattice" else Color(1, 1, 1, 0.9)
	for i: int in range(2, pts.size() - 1, 3):
		item.draw_line(pts[i], Vector2(pts[i].x, ground), support, line * 0.55, true)
	if feature == "lattice":
		for i: int in range(5, pts.size() - 5, 4):
			item.draw_line(Vector2(pts[i].x, ground), Vector2(pts[i + 3].x, lerpf(pts[i + 3].y, ground, 0.4)), support.darkened(0.2), line * 0.3, true)
	# The track, with a dark edge under it.
	item.draw_polyline(pts, color.darkened(0.3), line * 1.6, true)
	item.draw_polyline(pts, color, line, true)
	var mid: Vector2 = rect.position + point(look, 0.5) * rect.size
	var span: float = minf(rect.size.x, rect.size.y)
	match feature:
		"loop":
			var r: float = span * 0.2
			var c: Vector2 = Vector2(mid.x, mid.y - r)
			item.draw_arc(c, r, 0.0, TAU, 40, color.darkened(0.3), line * 1.6, true)
			item.draw_arc(c, r, 0.0, TAU, 40, color, line, true)
		"hang_loop":
			var r2: float = span * 0.18
			var c2: Vector2 = Vector2(mid.x, mid.y - r2)
			item.draw_arc(c2, r2, 0.0, TAU, 40, color.darkened(0.3), line * 1.6, true)
			item.draw_arc(c2, r2, 0.0, TAU, 40, color, line, true)
			_hanging_car(item, Vector2(rect.position.x + rect.size.x * 0.22, point(look, 0.2).y * rect.size.y + rect.position.y), line)
		"coil":
			var coil: PackedVector2Array = PackedVector2Array()
			for i: int in 41:
				var u: float = i / 40.0
				var th: float = u * TAU * 2.0
				coil.append(Vector2(mid.x - span * 0.34 + span * 0.68 * u + span * 0.07 * cos(th), mid.y - span * 0.2 + span * 0.12 * sin(th)))
			item.draw_polyline(coil, color.darkened(0.3), line * 1.6, true)
			item.draw_polyline(coil, color, line, true)
		"roll":
			var c3: Vector2 = Vector2(mid.x, mid.y - span * 0.17)
			item.draw_arc(c3, span * 0.13, -PI * 0.2, PI * 1.5, 30, Color.WHITE, line * 0.8, true)
			item.draw_colored_polygon(PackedVector2Array([c3 + Vector2(span * 0.13, -span * 0.05), c3 + Vector2(span * 0.22, span * 0.03), c3 + Vector2(span * 0.06, span * 0.04)]), Color.WHITE)
		"hang":
			_hanging_car(item, mid, line)
			_hanging_car(item, rect.position + point(look, 0.22) * rect.size, line)
		"launch":
			for k: int in 3:
				var x0: float = rect.position.x + rect.size.x * (0.1 + 0.09 * k)
				var y0: float = rect.position.y + rect.size.y * 0.62
				var h: float = rect.size.y * 0.1
				item.draw_polyline(PackedVector2Array([Vector2(x0, y0 - h), Vector2(x0 + h, y0), Vector2(x0, y0 + h)]), UiArt.GOLD, line * 0.9, true)
		"drop":
			pass
		"spin":
			var c4: Vector2 = rect.position + point(look, 0.28) * rect.size + Vector2(0.0, -line * 2.4)
			item.draw_arc(c4, line * 1.8, 0.0, TAU * 0.8, 16, Color.WHITE, line * 0.5, true)
	if feature != "hang" and feature != "hang_loop":
		_cars(item, rect, look, 0.3, line)


## The pictures of the rides that are not coasters, in the unit box of rect.
static func _special(item: CanvasItem, rect: Rect2, feature: String, color: Color, line: float) -> void:
	var o: Vector2 = rect.position
	var sz: Vector2 = rect.size
	var dark: Color = color.darkened(0.3)
	var ground: float = o.y + sz.y * 0.9
	match feature:
		"kart", "car", "story":
			# A winding road seen from the side-top, with a vehicle on it.
			var road: PackedVector2Array = PackedVector2Array()
			var wind: float = 3.0 if feature == "kart" else 1.5
			for i: int in 49:
				var u: float = i / 48.0
				road.append(o + Vector2(0.06 + 0.88 * u, 0.62 + 0.14 * sin(u * TAU * wind)) * sz)
			item.draw_polyline(road, Color("5b6fa8"), line * 3.2, true)
			item.draw_polyline(road, Color("8ea0d6"), line * 2.4, true)
			for i: int in range(1, 48, 4):
				item.draw_line(road[i], road[i + 1], Color.WHITE, line * 0.5, true)
			if feature == "story":
				# A show building with a dark door.
				var hall: Rect2 = Rect2(o + Vector2(0.52, 0.2) * sz, Vector2(0.4, 0.4) * sz)
				item.draw_rect(hall, color)
				item.draw_colored_polygon(PackedVector2Array([hall.position + Vector2(-line, 0), hall.position + Vector2(hall.size.x * 0.5, -sz.y * 0.14), hall.position + Vector2(hall.size.x + line, 0)]), dark)
				item.draw_rect(Rect2(hall.position + Vector2(hall.size.x * 0.32, hall.size.y * 0.42), Vector2(hall.size.x * 0.36, hall.size.y * 0.58)), Color("1f2a5c"))
			var at: Vector2 = road[12]
			_vehicle(item, at, line * (1.0 if feature != "kart" else 0.9), color, feature == "kart")
			_vehicle(item, road[26], line, Color("ffb800"), feature == "kart")
		"flume", "rapids", "splash":
			item.draw_rect(Rect2(o.x, o.y + sz.y * 0.78, sz.x, sz.y * 0.22), Color("5ec8f5"))
			var chute: PackedVector2Array = PackedVector2Array()
			var big: float = 1.0 if feature == "splash" else 0.7
			for i: int in 49:
				var u2: float = i / 48.0
				var y: float = 0.64
				if feature == "rapids":
					y = 0.6 + 0.04 * sin(u2 * TAU * 4.0)
				else:
					# A climb, a flat top, a plunge.
					y = 0.64 - 0.34 * big * smoothstep(0.1, 0.38, u2) * (1.0 - smoothstep(0.5, 0.7, u2))
				chute.append(o + Vector2(0.05 + 0.9 * u2, y) * sz)
			item.draw_polyline(chute, Color("3a78a8"), line * 3.0, true)
			item.draw_polyline(chute, Color("8fd8f5"), line * 1.6, true)
			if feature != "rapids":
				for i: int in range(2, 30, 4):
					item.draw_line(chute[i], Vector2(chute[i].x, ground), Color(1, 1, 1, 0.9), line * 0.5, true)
			var boat_at: Vector2 = chute[18] if feature != "rapids" else chute[16]
			if feature == "rapids":
				item.draw_circle(boat_at + Vector2(0, -line * 1.6), line * 2.6, color)
				item.draw_circle(boat_at + Vector2(0, -line * 1.6), line * 1.2, Color("1f2a5c"))
				for k: int in 3:
					item.draw_circle(o + Vector2(0.2 + 0.28 * k, 0.8) * sz, line * 1.4, Color("7b8aa8"))
			else:
				_vehicle(item, boat_at, line * 1.1, color, false)
				for k: int in 5:
					var a: float = PI * (1.1 + 0.2 * k)
					item.draw_arc(o + Vector2(0.78, 0.78) * sz, sz.y * (0.05 + 0.02 * (k % 2)), a, a + 0.5, 6, Color.WHITE, line * 0.7, true)
				item.draw_circle(o + Vector2(0.78, 0.74) * sz, sz.y * 0.03, Color.WHITE)
		"railway":
			var y0: float = o.y + sz.y * 0.7
			item.draw_line(Vector2(o.x + sz.x * 0.04, y0), Vector2(o.x + sz.x * 0.96, y0), color.darkened(0.4), line * 0.9, true)
			for i: int in 13:
				var x: float = o.x + sz.x * (0.06 + 0.075 * i)
				item.draw_line(Vector2(x, y0 - line * 1.2), Vector2(x, y0 + line * 1.2), Color("8a5a2b"), line * 0.7, true)
			# A small engine and two carriages.
			var x1: float = o.x + sz.x * 0.52
			item.draw_rect(Rect2(x1, y0 - sz.y * 0.2, sz.x * 0.2, sz.y * 0.14), color)
			item.draw_rect(Rect2(x1 + sz.x * 0.13, y0 - sz.y * 0.32, sz.x * 0.07, sz.y * 0.14), color.darkened(0.3))
			item.draw_rect(Rect2(x1 + sz.x * 0.01, y0 - sz.y * 0.28, sz.x * 0.04, sz.y * 0.1), Color("1f2a5c"))
			item.draw_circle(Vector2(x1 + sz.x * 0.045, y0 - sz.y * 0.07), line * 1.1, Color("1f2a5c"))
			item.draw_circle(Vector2(x1 + sz.x * 0.16, y0 - sz.y * 0.07), line * 1.1, Color("1f2a5c"))
			for k: int in 2:
				var cx: float = x1 - sz.x * (0.22 * (k + 1))
				item.draw_rect(Rect2(cx, y0 - sz.y * 0.18, sz.x * 0.19, sz.y * 0.12), Color("ffb800") if k == 0 else Color("38b6ff"))
				item.draw_circle(Vector2(cx + sz.x * 0.04, y0 - sz.y * 0.05), line * 0.9, Color("1f2a5c"))
				item.draw_circle(Vector2(cx + sz.x * 0.15, y0 - sz.y * 0.05), line * 0.9, Color("1f2a5c"))
			for i: int in 3:
				item.draw_circle(Vector2(x1 + sz.x * (0.16 + 0.02 * i), y0 - sz.y * (0.36 + 0.09 * i)), line * (0.9 + 0.3 * i), Color(1, 1, 1, 0.8 - 0.2 * i))
		"monorail":
			# The beam stands on pylons. The cars ride on top and wrap the beam
			# with a skirt, as the model does. A white car with a blue stripe.
			var beam_y: float = o.y + sz.y * 0.66
			var silver: Color = Color("aab4c8")
			for i: int in 5:
				var px: float = o.x + sz.x * (0.12 + 0.19 * i)
				item.draw_line(Vector2(px, beam_y), Vector2(px, ground), silver, line * 1.4, true)
			item.draw_line(Vector2(o.x + sz.x * 0.02, beam_y), Vector2(o.x + sz.x * 0.98, beam_y), silver.darkened(0.25), line * 2.4, true)
			item.draw_line(Vector2(o.x + sz.x * 0.02, beam_y - line * 0.6), Vector2(o.x + sz.x * 0.98, beam_y - line * 0.6), silver, line * 1.2, true)
			for k: int in 3:
				var cx2: float = o.x + sz.x * (0.08 + 0.3 * k)
				var car: Rect2 = Rect2(cx2, beam_y - sz.y * 0.3, sz.x * 0.28, sz.y * 0.3)
				var box: StyleBoxFlat = StyleBoxFlat.new()
				box.bg_color = color
				box.set_corner_radius_all(maxi(3, roundi(line * 2.2)))
				box.border_color = Color("c4cbdd")
				box.set_border_width_all(maxi(1, roundi(line * 0.25)))
				box.anti_aliasing = true
				item.draw_style_box(box, car)
				# The skirt that wraps the beam.
				item.draw_rect(Rect2(car.position.x + car.size.x * 0.12, beam_y - line * 0.2, car.size.x * 0.76, line * 1.6), color.darkened(0.12))
				item.draw_rect(Rect2(car.position + Vector2(car.size.x * 0.1, car.size.y * 0.5), Vector2(car.size.x * 0.8, car.size.y * 0.14)), Color("2b5be3"))
				item.draw_rect(Rect2(car.position + Vector2(car.size.x * 0.1, car.size.y * 0.14), Vector2(car.size.x * 0.8, car.size.y * 0.28)), Color("8fd8f5"))
		"chairlift":
			# A cable between two stations, chairs hanging from it.
			var a1: Vector2 = o + Vector2(0.1, 0.72) * sz
			var b1: Vector2 = o + Vector2(0.9, 0.3) * sz
			var steel: Color = Color("5b6fa8")
			for end_at: Vector2 in [a1, b1]:
				# A tower with a crossarm and a small station house at its foot.
				item.draw_line(end_at, Vector2(end_at.x, ground), Color(1, 1, 1, 0.95), line * 1.6, true)
				item.draw_line(end_at + Vector2(-line * 2.0, 0), end_at + Vector2(line * 2.0, 0), steel, line * 1.2, true)
				item.draw_rect(Rect2(end_at.x - line * 3.0, ground - line * 3.2, line * 6.0, line * 3.2), steel)
			item.draw_line(a1, b1, steel.darkened(0.4), line * 1.3, true)
			for t2: float in [0.22, 0.5, 0.78]:
				var p: Vector2 = a1.lerp(b1, t2)
				var drop: float = line * 3.4
				item.draw_line(p, p + Vector2(0, drop), Color("2a3450"), line * 0.8, true)
				# Seat, back and bar of a two seat chair, with a rider.
				item.draw_rect(Rect2(p + Vector2(-line * 2.6, drop), Vector2(line * 5.2, line * 1.3)), color)
				item.draw_rect(Rect2(p + Vector2(line * 1.5, drop - line * 2.4), Vector2(line * 1.1, line * 2.6)), color.darkened(0.2))
				item.draw_line(p + Vector2(-line * 2.6, drop - line * 1.6), p + Vector2(-line * 2.6, drop + line * 0.6), Color("2a3450"), line * 0.5, true)
				item.draw_circle(p + Vector2(-line * 0.6, drop - line * 1.2), line * 0.8, Color("ff8fc4"))
				item.draw_circle(p + Vector2(line * 0.9, drop - line * 1.2), line * 0.8, Color("ffd24a"))


## A small car or boat seen from the side.
static func _vehicle(item: CanvasItem, at: Vector2, line: float, color: Color, low: bool) -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(maxi(2, roundi(line * 1.0)))
	box.anti_aliasing = true
	var h: float = line * (1.6 if low else 2.2)
	item.draw_style_box(box, Rect2(at + Vector2(-line * 2.6, -h - line), Vector2(line * 5.2, h)))
	item.draw_circle(at + Vector2(0, -h - line * 1.6), line * 0.8, Color("ff8fc4"))
	item.draw_circle(at + Vector2(-line * 1.6, -line * 0.9), line * 0.7, Color("1f2a5c"))
	item.draw_circle(at + Vector2(line * 1.6, -line * 0.9), line * 0.7, Color("1f2a5c"))


static func _cars(item: CanvasItem, rect: Rect2, look: Dictionary, t: float, line: float) -> void:
	for k: int in 3:
		var u: float = clampf(t - 0.03 * k, 0.0, 1.0)
		var at: Vector2 = rect.position + point(look, u) * rect.size
		var ahead: Vector2 = rect.position + point(look, minf(1.0, u + 0.01)) * rect.size
		item.draw_set_transform_matrix(Transform2D((ahead - at).angle(), at))
		var car: Rect2 = Rect2(-line * 1.5, -line * 2.2, line * 3.0, line * 1.7)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = UiArt.GOLD if k % 2 == 0 else Color("38b6ff")
		box.set_corner_radius_all(maxi(1, roundi(line * 0.7)))
		box.anti_aliasing = true
		item.draw_style_box(box, car)
		item.draw_circle(Vector2(0.0, -line * 2.5), line * 0.55, Color("ff8fc4"))
	item.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _hanging_car(item: CanvasItem, at: Vector2, line: float) -> void:
	for k: int in 2:
		var x: float = at.x + line * 3.6 * k
		item.draw_line(Vector2(x, at.y), Vector2(x, at.y + line * 1.6), Color.WHITE, line * 0.4, true)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = UiArt.GOLD if k == 0 else Color("38b6ff")
		box.set_corner_radius_all(maxi(1, roundi(line * 0.7)))
		box.anti_aliasing = true
		item.draw_style_box(box, Rect2(x - line * 1.5, at.y + line * 1.5, line * 3.0, line * 1.7))
		item.draw_circle(Vector2(x, at.y + line * 3.7), line * 0.55, Color("ff8fc4"))


static func _water(item: CanvasItem, rect: Rect2) -> void:
	var y: float = rect.position.y + rect.size.y * 0.82
	var band: Rect2 = Rect2(rect.position.x, y, rect.size.x, rect.size.y * 0.18)
	item.draw_rect(band, Color("5ec8f5"))
	for i: int in 7:
		var x: float = rect.position.x + rect.size.x * (0.08 + 0.14 * i)
		item.draw_arc(Vector2(x, y + rect.size.y * 0.05), rect.size.y * 0.04, PI, TAU, 8, Color.WHITE, 2.0, true)
