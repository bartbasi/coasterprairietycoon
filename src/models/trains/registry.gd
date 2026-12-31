# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Track and train looks for tracked rides. A coaster def picks them with two
## optional strings in model_params, "track_look" and "train_look", and its
## colors with "colors": a list of two or three color names (rail, support,
## train). Anything missing or unknown falls back to a default, so a new
## coaster type always draws.
##
## The track view calls resolve() once per ride and hands the result to
## TrackLooks (rails, supports, lift, station) and TrainCars (the cars).

const Palette = preload("res://src/models/trains/train_palette.gd")
## Packs of looks (pack_k.gd, pack_l.gd): each lists its own TRACKS and TRAINS.
const StationStyles = preload("res://src/models/trains/station_styles.gd")
const PackK = preload("res://src/models/trains/pack_k.gd")
const PackL = preload("res://src/models/trains/pack_l.gd")

## Track looks. The first is the default.
const BASE_TRACK_LOOKS: Array[String] = [
	"steel_tube", "wood", "mine", "mouse", "inverted", "bobsled", "flume", "hybrid", "launch",
	"kart_track", "guide_rail", "show_tunnel", "railway", "monorail_beam", "cable", "log_channel", "rapids_channel", "splash_channel",
]
## Train looks. The first is the default.
const BASE_TRAIN_LOOKS: Array[String] = [
	"sleek", "classic_wood", "mine_cart", "mouse_car", "spinning", "inverted", "suspended", "flying",
	"stand_up", "hyper", "launch_rocket", "vertical_drop", "bobsled", "wing", "water_boat", "junior_animal",
	"kart", "vintage_car", "story_car", "steam_train", "monorail", "monorail_hung", "chair", "log", "raft", "splash_boat",
]

## Every look: the base ones, then the packs'.
static var TRACK_LOOKS: Array[String] = _all_looks(BASE_TRACK_LOOKS, true)
static var TRAIN_LOOKS: Array[String] = _all_looks(BASE_TRAIN_LOOKS, false)

## Per track look: default colors (rail, support, train) and default train.
const BASE_TRACK_DEFAULTS: Dictionary[String, Array] = {
	"steel_tube": ["red", "white", "blue", "sleek"],
	"wood": ["timber", "white", "red", "classic_wood"],
	"mine": ["rust", "timber_dark", "orange", "mine_cart"],
	"mouse": ["yellow", "sky", "magenta", "mouse_car"],
	"inverted": ["teal", "yellow", "magenta", "inverted"],
	"bobsled": ["sky", "white", "red", "bobsled"],
	"flume": ["white", "mint", "orange", "water_boat"],
	"hybrid": ["magenta", "timber", "violet", "sleek"],
	"launch": ["blue", "white", "orange", "launch_rocket"],
	"kart_track": ["red", "white", "yellow", "kart"],
	"guide_rail": ["leaf", "white", "red", "vintage_car"],
	"show_tunnel": ["violet", "gold", "teal", "story_car"],
	"railway": ["steel_dark", "timber", "red", "steam_train"],
	"monorail_beam": ["white", "white", "sky", "monorail"],
	"cable": ["steel_dark", "orange", "yellow", "chair"],
	"log_channel": ["timber", "timber_dark", "timber", "log"],
	"rapids_channel": ["concrete", "timber_dark", "orange", "raft"],
	"splash_channel": ["white", "teal", "red", "splash_boat"],
}

## Train looks that hang under the rail, so they need the inverted track.
const BASE_HANGING: Array[String] = ["inverted", "suspended", "flying", "monorail_hung", "chair"]
static var HANGING: Array[String] = _train_list(BASE_HANGING, "hang")
## Train looks a hanging type swaps for the version that hangs, and back.
const HANG_TWIN: Dictionary[String, String] = {"monorail": "monorail_hung"}
## Track looks that carry their own hanging rail, so a hanging train keeps them.
const BASE_HANG_TRACKS: Array[String] = ["inverted", "monorail_beam", "cable"]
static var HANG_TRACKS: Array[String] = _track_list(BASE_HANG_TRACKS, "hang")
## Drawn track sits this far over the simulation's line, so coaster track at
## ground level shows its ties and spine. Road and rail rides sit on the
## ground instead.
const LIFT: float = 0.42
const LOW_LIFT: float = 0.04
const BASE_LOW_TRACKS: Array[String] = ["kart_track", "guide_rail", "show_tunnel", "railway"]
static var LOW_TRACKS: Array[String] = _track_list(BASE_LOW_TRACKS, "low")
## Looks that float in water: splashes at the foot of drops.
const BASE_WATER_TRAINS: Array[String] = ["water_boat", "log", "raft", "splash_boat"]
static var WATER_TRAINS: Array[String] = _train_list(BASE_WATER_TRAINS, "water")
## Train looks that only make sense on one track look, used when the def names
## a train look and no track look.
const BASE_TRAIN_TRACK: Dictionary[String, String] = {
	"inverted": "inverted", "suspended": "inverted", "flying": "inverted",
	"classic_wood": "wood", "mine_cart": "mine", "mouse_car": "mouse", "spinning": "mouse",
	"bobsled": "bobsled", "water_boat": "flume", "launch_rocket": "launch",
	"kart": "kart_track", "vintage_car": "guide_rail", "story_car": "show_tunnel", "steam_train": "railway",
	"monorail": "monorail_beam", "monorail_hung": "monorail_beam", "chair": "cable", "log": "log_channel",
	"raft": "rapids_channel", "splash_boat": "splash_channel",
}

static var TRACK_DEFAULTS: Dictionary[String, Array] = _track_defaults()
static var TRAIN_TRACK: Dictionary[String, String] = _train_track()


## The base looks, then the looks of each pack.
static func _all_looks(base: Array[String], tracks: bool) -> Array[String]:
	var out: Array[String] = base.duplicate()
	for pack_tables: Dictionary in [PackK.TRACKS if tracks else PackK.TRAINS, PackL.TRACKS if tracks else PackL.TRAINS]:
		for id: String in pack_tables:
			if not out.has(id):
				out.append(id)
	return out


## Base list plus the pack track looks whose table says key is true.
static func _track_list(base: Array[String], key: String) -> Array[String]:
	var out: Array[String] = base.duplicate()
	for t: Dictionary in [PackK.TRACKS, PackL.TRACKS]:
		for id: String in t:
			if (t[id] as Dictionary).get(key, false) == true and not out.has(id):
				out.append(id)
	return out


## Base list plus the pack train looks whose table says key is true.
static func _train_list(base: Array[String], key: String) -> Array[String]:
	var out: Array[String] = base.duplicate()
	for t: Dictionary in [PackK.TRAINS, PackL.TRAINS]:
		for id: String in t:
			if (t[id] as Dictionary).get(key, false) == true and not out.has(id):
				out.append(id)
	return out


static func _track_defaults() -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = BASE_TRACK_DEFAULTS.duplicate()
	for t: Dictionary in [PackK.TRACKS, PackL.TRACKS]:
		for id: String in t:
			var d: Dictionary = t[id]
			var cols: Array = d.get("colors", ["red", "white", "blue"])
			out[id] = [str(cols[0]), str(cols[1]), str(cols[2]), str(d.get("train", "sleek"))]
	return out


static func _train_track() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = BASE_TRAIN_TRACK.duplicate()
	for t: Dictionary in [PackK.TRAINS, PackL.TRAINS]:
		for id: String in t:
			out[id] = str((t[id] as Dictionary).get("track", "steel_tube"))
	return out


## The pack that owns a track look or a train look, or null.
static func pack_of_track(kind: String) -> GDScript:
	if PackK.TRACKS.has(kind):
		return PackK
	if PackL.TRACKS.has(kind):
		return PackL
	return null


static func pack_of_train(train: String) -> GDScript:
	if PackK.TRAINS.has(train):
		return PackK
	if PackL.TRAINS.has(train):
		return PackL
	return null


## The table row of a pack track look, empty when it is not one.
static func pack_track_info(kind: String) -> Dictionary:
	for t: Dictionary in [PackK.TRACKS, PackL.TRACKS]:
		if t.has(kind):
			return t[kind]
	return {}


## A pack train look's flag (rear, all_front, hands), false when it is not one.
static func train_flag(train: String, key: String) -> bool:
	for t: Dictionary in [PackK.TRAINS, PackL.TRAINS]:
		if t.has(train):
			return (t[train] as Dictionary).get(key, key == "hands") == true
	return false


## The look of one coaster def (null gives the defaults):
## track, train (look names), rail, support, train_color, trim, accent
## (linear colors), hang (cars hang under the rail), raise (meters from the
## station platform up to the rail, for hanging types) and key (a string that
## changes when any of them does). A def that hangs (track "hang") always
## gets a hanging train, and one that does not never does.
static func resolve(def: RideDef) -> Dictionary:
	if def == null:
		return resolve_params({})
	var hang: bool = def.track.get("hang", false) == true
	var raise: float = 0.0
	if hang:
		raise = 1.0
		var c: Variant = def.track.get("clearances")
		if c is Dictionary and ((c as Dictionary).get("below") is float or (c as Dictionary).get("below") is int):
			raise = float(ceili(clampf(float((c as Dictionary)["below"]), 0.0, 16.0) - 0.01))
	var look: Dictionary = resolve_params(def.model_params, 1 if hang else 0, raise)
	# The type id picks a station style before the track look does.
	look["type"] = def.id
	var style: String = StationStyles.of(look)
	if style != "":
		look["key"] = str(look["key"]) + "|" + style
	return look


## The look of a ride whose player chose its cars (FEATURES F21): the type's
## own look with the train look swapped. The track look and the station style
## stay. A choice the looks can not carry (an unknown id, or one that would
## change the track) gives the usual look.
static func resolve_ride(def: RideDef, train_look: String) -> Dictionary:
	var base: Dictionary = resolve(def)
	base["asked"] = train_look
	if def == null or train_look == "" or train_look == str(base["train"]) or not TRAIN_LOOKS.has(train_look):
		return base
	var params: Dictionary = def.model_params.duplicate()
	var hang: bool = def.track.get("hang", false) == true
	var raise: float = float(base["raise"]) if hang else 0.0
	var plain: Dictionary = resolve_params(params, 1 if hang else 0, raise)
	params["train_look"] = train_look
	params["track_look"] = str(base["track"])
	var alt: Dictionary = resolve_params(params, 1 if hang else 0, raise)
	if str(alt["track"]) != str(base["track"]) or str(alt["train"]) != train_look:
		return base
	# What resolve() added after the plain key (the station style) stays.
	var tail: String = str(base["key"]).substr(str(plain["key"]).length())
	for k: String in ["train", "hang", "raise"]:
		base[k] = alt[k]
	base["key"] = str(alt["key"]) + tail
	return base


## hang: 1 the type hangs, 0 it does not, -1 unknown (the train look decides).
static func resolve_params(params: Dictionary, hang: int = -1, raise: float = 4.0) -> Dictionary:
	var track: String = str(params.get("track_look", ""))
	var train: String = str(params.get("train_look", ""))
	if not TRAIN_LOOKS.has(train):
		train = ""
	if not TRACK_LOOKS.has(track):
		track = TRAIN_TRACK.get(train, TRACK_LOOKS[0]) if train != "" else TRACK_LOOKS[0]
	var defaults: Array = TRACK_DEFAULTS[track]
	if train == "":
		train = str(defaults[3])
	# The type decides whether cars hang; the looks follow it.
	if hang == 1 and HANG_TWIN.has(train):
		train = HANG_TWIN[train]
	elif hang == 0:
		for k: String in HANG_TWIN:
			if HANG_TWIN[k] == train:
				train = k
	if hang == 1 and not HANGING.has(train):
		track = "inverted"
		train = "inverted"
	elif hang == 0:
		if HANGING.has(train):
			train = "sleek"
		if track == "inverted":
			track = "steel_tube"
	# A hanging train needs track above it, whatever the def says.
	if HANGING.has(train) and not HANG_TRACKS.has(track):
		track = TRAIN_TRACK.get(train, "inverted")
	elif not HANGING.has(train) and track == "inverted":
		train = "inverted"
	var names: Array[String] = [str(defaults[0]), str(defaults[1]), str(defaults[2])]
	var given: Variant = params.get("colors")
	if given is Array:
		var list: Array = given as Array
		for i: int in mini(3, list.size()):
			var n: String = str(list[i])
			if Palette.known(n):
				names[i] = n
	var train_col: Color = Palette.color(names[2])
	var trim: Color = Palette.color("white")
	# Gold trim on light trains, so the trim still shows.
	if train_col.get_luminance() > 0.55:
		trim = Palette.color("navy")
	return {
		"track": track,
		"train": train,
		"rail": Palette.color(names[0]),
		"support": Palette.color(names[1]),
		"train_color": train_col,
		"trim": trim,
		"accent": Palette.color("gold"),
		"names": names,
		"hang": HANGING.has(train),
		"lift": track_lift(track),
		"raise": raise if HANGING.has(train) else 0.0,
		"key": "%s|%s|%s|%.1f" % [track, train, ",".join(names), raise if HANGING.has(train) else 0.0],
	}


static func track_lift(track: String) -> float:
	return LOW_LIFT if LOW_TRACKS.has(track) else LIFT


## How far over the simulation's line a train look's cars ride.
static func train_lift(train: String) -> float:
	return track_lift(str(TRAIN_TRACK.get(train, "")))


## True when the look hangs its cars under the rail.
static func hangs(look: Dictionary) -> bool:
	return HANGING.has(str(look.get("train", "")))


## Half the width of a car of this train look, for station platforms.
static func car_half_width(train: String) -> float:
	for t: Dictionary in [PackK.TRAINS, PackL.TRAINS]:
		if t.has(train):
			return float((t[train] as Dictionary).get("half_width", 0.8))
	match train:
		"vertical_drop":
			return 2.2
		"wing":
			return 2.35
		"spinning":
			return 1.15
		"flying", "inverted", "stand_up":
			return 1.25
		"water_boat", "log":
			return 1.0
		"kart":
			return 1.7
		"raft":
			return 1.7
		"splash_boat":
			return 1.45
		"monorail", "monorail_hung":
			return 1.25
		"steam_train", "story_car":
			return 0.95
		"chair":
			return 1.1
	return 0.8
