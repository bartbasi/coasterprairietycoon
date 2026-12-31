# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiShowFill
extends RefCounted
## "Fill for me": a pleasant show for a music track, made on its beats from the
## launch pads the park has. It is plain arithmetic, so the same track and the
## same pads always give the same show. It draws no random number.
##
## The show has five parts: a quiet start of comets, a verse of bursts on the
## strong beats, a build that gets busier and louder, a chorus of high bursts
## and rings, and a finale that ends in a ground fountain on every pad. Each
## cue has a priority. When the cash is short or the show would be too long the
## fill keeps the cues of the lowest priorities, so the finale always stays.
## The caller sends the cues with the existing cue commands.

## The most cues a fill makes, below the 200 a show may hold.
const MAX_FILL: int = 150
## The last cue is this long before the end of the music, so it can finish.
const TAIL_MS: int = 2000
const PALETTE_VERSE: PackedStringArray = ["gold", "blue", "red", "green"]
const PALETTE_BUILD: PackedStringArray = ["red", "gold", "violet", "blue"]
const PALETTE_CHORUS: PackedStringArray = ["violet", "gold", "white", "green", "red"]
const PALETTE_FINALE: PackedStringArray = ["gold", "white", "red", "gold", "white"]


## The cues for a track and a list of launch pad ids, as FireworksArea.cue()
## dictionaries sorted by time, spending at most the budget (cents; below zero
## for no limit). Empty when there are no pads or the budget buys nothing.
static func make(park: Park, track: ShowTrackDef, pads: PackedInt32Array, budget: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if park == null or track == null or pads.is_empty():
		return out
	var all: Array[Dictionary] = _candidates(track, pads)
	for level: int in range(3, -1, -1):
		var picked: Array[Dictionary] = _at_level(all, level)
		if picked.size() <= MAX_FILL and (budget < 0 or cost_of(park, picked) <= budget):
			return _plain(picked)
	# Even the finale alone is too much: keep its last part.
	var rest: Array[Dictionary] = _at_level(all, 0)
	while not rest.is_empty() and (rest.size() > MAX_FILL or (budget >= 0 and cost_of(park, rest) > budget)):
		rest.remove_at(0)
	return _plain(rest)


## What a list of cues costs for one run (ECONOMY 12).
static func cost_of(park: Park, cues: Array[Dictionary]) -> int:
	var total: int = 0
	for c: Dictionary in cues:
		total += Fireworks.cue_cost(park, str(c["effect"]))
	return total


## How much a fill may spend: the cash shown, with a soft aim at two fifths of
## it when that still buys a show, so one run does not empty the till. Below
## zero when money is off.
static func budget_for(park: Park) -> int:
	var cash: int = UiShowWords.cash_limit(park)
	if cash < 0:
		return -1
	return clampi(cash * 2 / 5, mini(cash, 3000), cash)


# The plan ---------------------------------------------------------------------------

## Every cue the show could have, with a priority (0 always kept, 3 first to
## go) and a sort key, in time order.
static func _candidates(track: ShowTrackDef, pads: PackedInt32Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var beat: float = 60000.0 / float(maxi(1, track.tempo_bpm))
	var half: float = beat * 0.5
	var bar_ms: float = beat * 4.0
	var end_ms: int = track.length_s * 1000 - TAIL_MS
	var bars: int = maxi(2, int(floor(float(end_ms) / bar_ms)))
	var finale_bars: int = clampi(bars / 10, 2, 4)
	var intro_bars: int = maxi(1, bars / 8)
	var counter: int = 0
	var pad_count: int = pads.size()
	for b: int in bars:
		var section: int = 0
		var frac: float = float(b) / float(bars)
		if b >= bars - finale_bars:
			section = 4
		elif b < intro_bars:
			section = 0
		elif frac < 0.4:
			section = 1
		elif frac < 0.68:
			section = 2
		else:
			section = 3
		var last_bar: bool = b == bars - 1
		for u: int in 8:
			var ms: int = roundi(float(b) * bar_ms + float(u) * half)
			if ms > end_ms or ms >= track.length_s * 1000:
				continue
			var plan: Array = _plan(section, u, last_bar, b == 0)
			for entry: Array in plan:
				var effect: String = str(entry[0])
				var height: String = str(entry[1])
				var priority: int = int(entry[2])
				var everywhere: bool = bool(entry[3])
				var palette: PackedStringArray = _palette(section)
				if everywhere:
					for p: int in pad_count:
						out.append({"ms": ms, "pad": pads[p], "effect": effect, "color": palette[(counter + p) % palette.size()], "height": height, "priority": priority})
					counter += 1
				else:
					out.append({"ms": ms, "pad": pads[counter % pad_count], "effect": effect, "color": palette[counter % palette.size()], "height": height, "priority": priority})
					counter += 1
	return out


## The cues of one half beat: [effect, height, priority, on every pad].
static func _plan(section: int, unit: int, last_bar: bool, first_bar: bool) -> Array:
	var out: Array = []
	match section:
		0:
			if unit == 0:
				out.append(["comet", "mid", 1 if first_bar else 2, false])
			elif unit == 4:
				out.append(["comet", "high", 3, false])
		1:
			if unit == 0:
				out.append(["peony", "mid", 1, false])
			elif unit == 4:
				out.append(["willow", "mid", 2, false])
		2:
			match unit:
				0:
					out.append(["peony", "mid", 1, false])
				2:
					out.append(["comet", "low", 3, false])
				4:
					out.append(["crackle", "mid", 2, false])
				6:
					out.append(["comet", "mid", 3, false])
		3:
			match unit:
				0:
					out.append(["ring", "high", 1, false])
					out.append(["peony", "high", 2, false])
				2:
					out.append(["strobe", "low", 3, false])
				4:
					out.append(["palm", "high", 1, false])
				6:
					out.append(["crackle", "low", 3, false])
		4:
			if last_bar:
				if unit == 0:
					out.append(["fountain", "ground", 0, true])
					out.append(["willow", "high", 0, false])
				elif unit == 4:
					out.append(["peony", "high", 0, true])
			else:
				match unit:
					0:
						out.append(["peony", "high", 0, true])
					2, 6:
						out.append(["crackle", "mid", 2, false])
					4:
						out.append(["palm", "high", 1, false])
					1, 3, 5, 7:
						out.append(["comet", "high", 3, false])
	return out


static func _palette(section: int) -> PackedStringArray:
	match section:
		1:
			return PALETTE_VERSE
		2:
			return PALETTE_BUILD
		3:
			return PALETTE_CHORUS
		4:
			return PALETTE_FINALE
	return PackedStringArray(["gold", "white"])


## The cues of a priority up to level, in time order (the order they were
## made in is already by time).
static func _at_level(all: Array[Dictionary], level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in all:
		if int(c["priority"]) <= level:
			out.append(c)
	return out


## The cues without the priority, in the shape the commands take.
static func _plain(list: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in list:
		out.append(FireworksArea.cue(int(c["ms"]), int(c["pad"]), str(c["effect"]), str(c["color"]), str(c["height"])))
	return out
