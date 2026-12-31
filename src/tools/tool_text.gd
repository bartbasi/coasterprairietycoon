# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ToolText
extends RefCounted
## Turns a CommandResult into plain words for the player (UX 4.9). The
## simulation never builds UI strings; this file does. Exact strings move to
## the translation table later.
##
## Data keys read from a refused result, all optional:
##   "kind", "id": the object in the way (World.EL_* and its id), or a
##       blocker dictionary under "blocker" shaped like World.blocker().
##   "from", "to" or "height": heights of the conflict in meters.
##   "need", "have": meters of clearance needed and there.
##   "segment": own track piece index. "max": height limit in meters.
##   "cost", "cash": cents. "name": a feature or element name.
##   "left": meters left under a height limit. "reason": a World.blocker reason.


## "$1,234". Negative amounts get a minus sign. Cents are dropped when whole.
static func money(cents: int) -> String:
	var negative: bool = cents < 0
	var c: int = absi(cents)
	@warning_ignore("integer_division")
	var dollars: int = c / 100
	var rest: int = c % 100
	var digits: String = str(dollars)
	var grouped: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			grouped = "," + grouped
		grouped = digits[i] + grouped
		count += 1
	var text: String = "$" + grouped
	if rest != 0:
		text += ".%02d" % rest
	return ("-" if negative else "") + text


## "Path, 7 tiles" style counts.
static func count(n: int, one: String, many: String) -> String:
	return "%d %s" % [n, one if n == 1 else many]


## Finish it for me, line one before the player pays: "12 pieces, $3,400."
## (no price with money off).
## cents is what Build really charges: the new pieces less what the pieces taken
## off pay back, so it can be 0 or below. At 0 the words say why ("paid for by the
## 9 taken off"), below 0 they say the money that comes back. short is the same in
## fewer words, for a narrow strip.
## own is how many pieces the player laid, the station not counted (0 when not
## known). A finish that takes off more than a third of them
## (finish_takes_most) says that here instead, the first thing one reads:
## "Takes off 13 of your 15 pieces." Line two then starts with what it lays
## and costs (finish_lays), so both fit on every screen.
static func finish_line1(pieces: int, cents: int, money_on: bool, took_off: int = 0, short: bool = false, own: int = 0) -> String:
	if finish_takes_most(took_off, own):
		return finish_take_words(took_off, own, short)
	var text: String = count(pieces, "piece", "pieces")
	if not money_on:
		return text + "."
	if cents > 0:
		return "%s, %s." % [text, money(cents)]
	if cents < 0:
		if short:
			return "%s, %s back." % [text, money(-cents)]
		return "%s. You get %s back." % [text, money(-cents)]
	if took_off > 0 and not short:
		return "%s, paid for by the %s taken off." % [text, "piece" if took_off == 1 else "%d" % took_off]
	return "%s, no charge." % text


## True when a finish takes off more than a third of the pieces the player laid
## (own), so its words say that first. Pure.
static func finish_takes_most(took_off: int, own: int) -> bool:
	return own > 0 and took_off > 0 and took_off * 3 > own


## How much of the player's own track a finish takes off: "Takes off 13 of your
## 15 pieces." (short: "Takes off 13 of your 15."), or all of it.
static func finish_take_words(took_off: int, own: int, short: bool = false) -> String:
	if took_off >= own:
		if own == 1:
			return "Takes off your only piece."
		return "Takes off all %d." % own if short else "Takes off all %d of your pieces." % own
	if short:
		return "Takes off %d of your %d." % [took_off, own]
	return "Takes off %d of your %d pieces." % [took_off, own]


## What a finish lays and what Build charges, when line one says the take off
## (finish_takes_most): "21 new pieces, $3,400.", "21 new pieces, $43 back."
## or "21 new pieces, no charge." (no price with money off). short drops
## "pieces".
static func finish_lays(pieces: int, cents: int, money_on: bool, short: bool = false) -> String:
	var lays: String = ("%d new" % pieces) if short and money_on else count(pieces, "new piece", "new pieces")
	if not money_on:
		return lays + "."
	if cents > 0:
		return "%s, %s." % [lays, money(cents)]
	if cents < 0:
		return "%s, %s back." % [lays, money(-cents)]
	return "%s, no charge." % lays


## How many sentences at the start of line two always stay on a narrow strip:
## the plain words are two that stay together, and what the finish lays and
## costs comes before them when line one says the take off. Pure.
static func finish_line2_keep(plain: bool, took_off: int, own: int) -> int:
	return (2 if plain else 1) + (1 if plain and finish_takes_most(took_off, own) else 0)


## The name of a style in lower case: "simple", "gentle" or "wild".
static func finish_style_name(style: int) -> String:
	return ["simple", "gentle", "wild"][clampi(style, 0, 2)]


## What a style is, short, where the player chooses.
static func finish_style_words(style: int) -> String:
	return ["Simple goes straight home.", "Gentle goes on calmly.", "Wild goes on fast."][clampi(style, 0, 2)]


## The strip's first line while a Gentle or Wild finish is looked for: it says
## the style. Simple keeps the old words.
static func finish_looking(style: int) -> String:
	if style == TrackFinisher.Style.SIMPLE:
		return "Looking for a way..."
	return "Looking for a %s finish..." % finish_style_name(style)


## The strip's second line while a finish is looked for, with a choice of
## styles: what the style is and how to stop.
static func finish_looking_words(style: int) -> String:
	return "%s Tap another style, or Cancel." % finish_style_words(style)


## A Gentle or Wild finish that was not found: Simple's was kept, and the words
## say so. They never say why, because the game does not know. short is for a narrow strip, least for the narrowest (big text).
## why is TrackFinisher.plain_why: "wild_enough" says the coaster is wild
## already (the one case where the game does know why); "not_found" and "" keep
## the words above.
static func finish_plain_words(style: int, short: bool = false, least: bool = false, why: String = "") -> String:
	if why == "wild_enough":
		if least:
			return "Already as wild as can be: Simple's."
		if short:
			return "Already as wild as guests can take: the simple one."
		return "This coaster is already as wild as guests can take. This is the simple finish."
	if least:
		return "No %s one found: Simple's." % finish_style_name(style)
	if short:
		return "No %s one found. This is the simple one." % finish_style_name(style)
	return "No %s finish found here. This is the simple one." % finish_style_name(style)


## Why a style's chip is off before a tap (TrackTool.barred_styles): why is
## "no_way" (Simple found no way back, and every style starts from it),
## "wild_enough" or "not_found". Short: it goes under the chip.
static func finish_barred_words(style: int, why: String) -> String:
	match why:
		"no_way":
			return "No way back yet."
		"wild_enough":
			return "Already as wild as can be."
	return "No %s finish here." % finish_style_name(style)


## The styles of finish the game can lay now (TrackFinisher.styles_ready):
## Simple always, Gentle and Wild when the finisher has them. The screens, the
## words and the tool all ask here. The finisher's function is looked up by
## name, so this keeps working before it exists (Simple only). A test sets
## styles_stand_in to stand for the list.
static var styles_stand_in: Array[int] = []


static func finish_styles() -> Array[int]:
	if not styles_stand_in.is_empty():
		return styles_stand_in
	var out: Array[int] = []
	var script: GDScript = TrackFinisher
	var found: bool = false
	for m: Dictionary in script.get_script_method_list():
		if str(m["name"]) == "styles_ready":
			found = true
	if found:
		for v: Variant in script.call("styles_ready"):
			if int(v) >= TrackFinisher.Style.SIMPLE and int(v) <= TrackFinisher.Style.WILD and not out.has(int(v)):
				out.append(int(v))
	if not out.has(TrackFinisher.Style.SIMPLE):
		out.push_front(TrackFinisher.Style.SIMPLE)
	return out


## The chips card shows only when there is a choice: two styles or more.
static func finish_has_choice() -> bool:
	return finish_styles().size() > 1


## "Gentle", "Gentle or Wild", "Simple, Gentle or Wild": style names from the list.
static func finish_names(styles: Array[int]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for style: int in styles:
		names.append(["Simple", "Gentle", "Wild"][style])
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " or " + names[names.size() - 1]


## Help words after "The game shows the simplest way home.": what the other
## styles are for, only those the game has, then Build.
static func finish_others_words(styles: Array[int]) -> String:
	var others: Array[int] = []
	var looks: PackedStringArray = PackedStringArray()
	for style: int in styles:
		if style != TrackFinisher.Style.SIMPLE:
			others.append(style)
			looks.append("a calmer" if style == TrackFinisher.Style.GENTLE else "a wilder")
	if others.is_empty():
		return "Then tap Build."
	var one: String = (looks[0] + " one") if looks.size() == 1 else "a calmer or a wilder one"
	return "Tap %s to see %s, then tap Build." % [finish_names(others), one]


## Help words for the choice: "Pick Simple, Gentle or Wild, then tap Build." or,
## with only Simple, "Then tap Build."
static func finish_pick_words(styles: Array[int]) -> String:
	if styles.size() <= 1:
		return "Then tap Build."
	return "Pick %s, then tap Build." % finish_names(styles)


## What else a finish adds, short and only when it does: "Adds a lift on piece
## 4.", "Adds a lift on pieces 2 to 6.", "Adds lifts on 2 climbs.", "Adds brakes."
## chain: the numbers of the pieces that get a chain, new ones only, as the
## player counts them (the station is piece 1). Pieces next to each other are
## one climb. brakes: how many pieces get brakes. launch: the change of the
## launch speed in m/s, 0.0 for none. trims: the player's own pieces that get
## a trim brake, numbered the same way. under: how many of the pieces go under
## the ground.
static func finish_adds(chain: PackedInt32Array, brakes: int, launch: float = 0.0, trims: PackedInt32Array = PackedInt32Array(), under: int = 0) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var runs: Array[Vector2i] = climbs(chain)
	if runs.size() == 1:
		var run: Vector2i = runs[0]
		if run.x == run.y:
			parts.append("Adds a lift on piece %d." % run.x)
		else:
			parts.append("Adds a lift on pieces %d to %d." % [run.x, run.y])
	elif runs.size() > 1:
		parts.append("Adds lifts on %d climbs." % runs.size())
	if brakes > 0:
		parts.append("Adds brakes.")
	# Brakes in the way home say it all: the trims sentence only when the route
	# itself adds none.
	if brakes <= 0:
		if trims.size() == 1:
			parts.append("Adds brakes on your piece %d." % trims[0])
		elif trims.size() == 2:
			parts.append("Adds brakes on your pieces %d and %d." % [trims[0], trims[1]])
		elif trims.size() > 2:
			parts.append("Adds brakes on %d of your pieces." % trims.size())
	if under > 0:
		parts.append("Goes under the ground.")
	if launch > 0.0:
		parts.append("Raises the launch speed.")
	elif launch < 0.0:
		parts.append("Lowers the launch speed.")
	return " ".join(parts)


## The climbs in a list of piece numbers: pieces next to each other are one.
## Each is Vector2i(first, last), in order.
static func climbs(chain: PackedInt32Array) -> Array[Vector2i]:
	var sorted: Array[int] = []
	for n: int in chain:
		if not sorted.has(n):
			sorted.append(n)
	sorted.sort()
	var out: Array[Vector2i] = []
	for n: int in sorted:
		if not out.is_empty() and out[out.size() - 1].y + 1 == n:
			out[out.size() - 1] = Vector2i(out[out.size() - 1].x, n)
		else:
			out.append(Vector2i(n, n))
	return out


## Finish it for me, line two: what it takes off first, then what the guess says
## of the finished ride, with where it is rough (finish_rough_words), or why it
## will not pass and what to do (finish_fail_words). guess is
## TrackFinisher.guess ({} when it can't say).
## short: the take off in fewer words, for a strip that is too narrow for the
## long ones (big text).
## own, pieces, cents and money_on as in finish_line1: when line one says the
## take off (finish_takes_most), this line starts with what the finish lays
## and costs (finish_lays) and does not say the take off again.
static func finish_line2(take_off: int, guess: Dictionary, short: bool = false, plain_style: int = -1, least: bool = false, plain_why: String = "", own: int = 0, pieces: int = 0, cents: int = 0, money_on: bool = false) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var most: bool = finish_takes_most(take_off, own)
	if most:
		parts.append(finish_lays(pieces, cents, money_on, short))
	if plain_style > TrackFinisher.Style.SIMPLE:
		parts.append(finish_plain_words(plain_style, short, least, plain_why))
	if take_off > 0 and not most:
		if short:
			parts.append("Takes off a piece first." if take_off == 1 else "Takes off %d pieces first." % take_off)
		else:
			parts.append("Takes off your last piece first." if take_off == 1 else "Takes off your last %d pieces first." % take_off)
	if guess.has("passes"):
		parts.append("Passes the test." if bool(guess["passes"]) else finish_fail_words(str(guess.get("fail", "")), short, least))
	var rough: String = finish_rough_words(guess, short, least)
	if not rough.is_empty():
		parts.append(rough)
	# A finish that fails its test has no guests to suit (TrackFinisher.guess
	# says -1).
	if guess.has("suits") and int(guess["suits"]) >= 0:
		parts.append("Suits about %d%% of guests." % clampi(int(guess["suits"]), 0, 100))
	return " ".join(parts)


## A finish whose own test failed (TrackFinisher.guess "passes" false), by
## what failed ("fail", TrackFinisher._fault): that it will not pass, why, and
## what the player can do, before Build. "" (not known) keeps the old words.
## short and least are for narrower strips.
static func finish_fail_words(fail: String, short: bool = false, least: bool = false) -> String:
	if fail.is_empty():
		return "May not pass the test."
	if least:
		return "Will not pass the test."
	var why: String = "the lap takes too long"
	var what: String = "Try another finish, or build the way home yourself."
	match fail:
		"overrun":
			why = "the train comes in too fast"
			what = "Lower your climb, or end with a flat run for brakes before the station."
		"stalled", "rolled back":
			why = "the train stops on a climb"
		"too fast":
			why = "the train goes faster than this ride allows"
		"crashed":
			why = "a train crashes"
	if short:
		return "Will not pass: %s." % why
	return "Will not pass the test: %s. %s" % [why, what]


## Where a finished ride goes past the warning limits, by its test
## (TrackFinisher.guess "rough"): "own" when the player's own part does,
## "added" when the finish's own pieces do (no calmer finish short enough was
## found). One plain sentence, "" when the ride stays within them. short and
## least are for narrower strips.
static func finish_rough_words(guess: Dictionary, short: bool = false, least: bool = false) -> String:
	var part: String = str(guess.get("rough", ""))
	if part != "own" and part != "added":
		return ""
	var what: int = int(guess.get("rough_what", 1))
	var g: float = float(guess.get("rough_g", 0.0))
	if part == "own":
		if short or least:
			return "Your part is rough."
		match what:
			2:
				return "The part you built is rough: %s g into the seats." % past_g(g, 2)
			3:
				return "The part you built is rough: riders lift out of their seats (%s g)." % past_g(g, 3)
		return "The part you built is rough: %s g sideways." % past_g(g, 1)
	if least:
		return "Rough ride."
	var how: String = "takes a turn too fast"
	if what != 1 and not bool(guess.get("rough_turn", false)):
		how = "goes over a top too fast" if what == 3 else "comes out of a dip too fast"
	if short:
		return "Rough: it %s." % how
	var felt: String = "%s g sideways" % past_g(g, 1) if what == 1 else "%s g" % past_g(g, what)
	return "Rough: the finish %s (%s)." % [how, felt]


## A g past a warning limit (TrackRatings), for the rough words: what 1 is
## sideways and 2 into the seats, both past above their limits, 3 out of the
## seats, past below its own. One place, as it reads best; where one place
## would show the limit itself or less (1.43 g sideways shows as 1.4, the
## limit), two places, rounded away from the limit (1.43, and 1.401 as
## 1.41), so a ride the words call rough never reads as at the limit.
static func past_g(g: float, what: int) -> String:
	var one: String = "%.1f" % g
	if what == 3:
		if one.to_float() < TrackRatings.G_DOWN_LIMIT:
			return one
		return "%.2f" % (floorf(g * 100.0) / 100.0)
	var limit: float = TrackRatings.G_UP_LIMIT if what == 2 else TrackRatings.G_LAT_LIMIT
	if one.to_float() > limit:
		return one
	return "%.2f" % (ceilf(g * 100.0) / 100.0)


## The name of a thing in the world, for "Blocked by {object}".
static func object_name(park: Park, kind: int, id: int) -> String:
	match kind:
		World.EL_PATH:
			var node: PathNode = park.world.paths.node(id)
			if node != null and node.kind == PathNode.KIND_QUEUE:
				return "a queue"
			return "a path"
		World.EL_RIDE, World.EL_TRACK, World.EL_GATE:
			var ride: Ride = park.rides.ride(id)
			if ride != null and not ride.name.is_empty():
				if kind == World.EL_GATE:
					return "%s's entrance or exit" % ride.name
				return ride.name
			return "a ride"
		World.EL_STALL:
			var stall: Stall = park.stalls.stall(id)
			if stall != null and not stall.name.is_empty():
				return stall.name
			return "a stall"
		World.EL_SCENERY:
			return "scenery"
		_:
			return "something"


## The reason a command was refused, in words. "" when the result is ok.
## Words for a wall in the way (DESIGN 18.1a, 18.1b), by what it is in the
## way of. "why" (gate, counter, path) names it when the simulation says;
## otherwise an edge with "bad" is ground being changed under a wall, an
## edge without it is water rising onto a walled tile.
static func wall_text(park: Park, d: Dictionary) -> String:
	var what: String = str(d["name"]) if d.has("name") else (object_name(park, int(d["kind"]), int(d.get("id", 0))) if d.has("kind") else "a wall")
	match str(d.get("why", "")):
		"gate":
			return "The ride's entrance or exit opens onto %s. Take it down, or turn the ride." % what
		"counter":
			return "The stall's counter faces %s. Take it down, or turn the stall." % what
		"path":
			return "%s stands between these paths. Use a door, or take the wall down." % (what.substr(0, 1).to_upper() + what.substr(1))
	if d.has("edge"):
		if d.has("bad"):
			return "A wall stands on this ground. Take the wall down before you change the ground."
		return "Water can't rise onto a tile with a wall. Take the wall down first."
	return "%s is in the way. Take the wall down first." % (what.substr(0, 1).to_upper() + what.substr(1))


## What a wall piece is called in a sentence: "hedge", "fence" or "wall".
## cap: the first letter big, for the start of a sentence.
static func wall_name(park: Park, id: int, cap: bool = false) -> String:
	var def_id: String = str(park.world.scenery_item(id).get("def", ""))
	var word: String = "wall"
	if def_id.contains("hedge"):
		word = "hedge"
	elif def_id.contains("fence"):
		word = "fence"
	return word.substr(0, 1).to_upper() + word.substr(1) if cap else word


## What opening gaps for a way says, before the tap: "Opens a gap in the
## hedge.", "Opens 2 gaps in the wall." Each stack of pieces on one edge is one
## gap. ids: the pieces taken down (a stack is more than one id).
static func gaps(park: Park, ids: PackedInt32Array) -> String:
	var places: Dictionary = {}
	var order: PackedStringArray = PackedStringArray()
	var seen: Dictionary = {}
	for id: int in ids:
		var item: Dictionary = park.world.scenery_item(id)
		if item.is_empty():
			continue
		var tile: Vector2i = item["tile"]
		var spot: String = "%d,%d,%d" % [tile.x, tile.y, int(item.get("edge", 0))]
		if seen.has(spot):
			continue
		seen[spot] = true
		var word: String = wall_name(park, id)
		if not places.has(word):
			places[word] = 0
			order.append(word)
		places[word] = int(places[word]) + 1
	var parts: PackedStringArray = PackedStringArray()
	for word: String in order:
		var n: int = int(places[word])
		parts.append(("a gap in the %s" % word) if n == 1 else ("%d gaps in the %s" % [n, word]))
	if parts.is_empty():
		return ""
	return "Opens %s." % " and ".join(parts)


static func _is_roof(park: Park, id: int) -> bool:
	if id == 0 or park == null:
		return false
	var def: SceneryDef = park.defs.scenery_item(str(park.world.scenery_item(id).get("def", "")))
	return def != null and str(def.model_params.get("piece", "")) == "roof"


## The element's word for sentences, by TrackPiece.element: "loop".
static func element_word(element: String) -> String:
	match element:
		"vertical_loop":
			return "loop"
		"half_loop":
			return "half loop"
		"inline_roll":
			return "roll"
		"corkscrew":
			return "corkscrew"
		"helix":
			return "helix"
		"s_bend":
			return "S-bend"
	return "element"


## What to try after a test where the train rolled back or stalled inside a
## loop or another element (UX 4.20). A lift or a gentler climb does not help
## there: the hill before it does, or a smaller element. "" when the failure
## is not inside an element, so the card keeps its usual advice.
static func element_fail_advice(ride: Ride) -> String:
	if ride == null or ride.track == null or ride.test_fail.is_empty():
		return ""
	if not (ride.test_fail.contains("rolled back") or ride.test_fail.contains("stalled")):
		return ""
	var t: TrackRide = ride.track
	if t.hazard_segment < 0 or t.hazard_segment >= t.segments.size():
		return ""
	var p: TrackPiece = TrackCatalog.piece(t.segments[t.hazard_segment].piece)
	if p == null or p.element.is_empty():
		return ""
	var word: String = element_word(p.element)
	if p.size == "medium" or p.size == "large":
		return "Make the hill before the %s higher, or pick a smaller %s." % [word, word]
	return "Make the hill before the %s higher, or take the %s out." % [word, word]


## The words for a train that does not get through a loop, roll or other
## element, with about how many meters higher the hill before it should start
## (TrackArea.cure's more_height, in half meters).
## "The train does not get through the loop. Start about 15 m higher before it."
static func too_slow_words(element: String, meters: float) -> String:
	var word: String = element_word(element)
	if meters <= 0.0:
		return "The train does not get through the %s. Start the hill before it higher." % word
	var amount: String = str(int(meters)) if is_equal_approx(meters, roundf(meters)) else "%.1f" % meters
	return "The train does not get through the %s. Start about %s m higher before it." % [word, amount]


## The words for a train that runs out of speed after a block brake or trim
## brakes (TrackArea.cure "brake_slow"), naming the run's first piece as the
## test names pieces, from 1.
## "The train leaves the block brake on piece 12 too slowly. Put the brake higher up, or lower the hills after it."
static func brake_slow_words(brakes: String, piece: int) -> String:
	if brakes == "block":
		return "The train leaves the block brake on piece %d too slowly. Put the brake higher up, or lower the hills after it." % piece
	return "The brakes on piece %d slow the train too much. Set them faster, or lower the hills after them." % piece


## The cure words for a failed test, or "" when TrackArea.cure has none (the
## test passed, failed another way, or the train stopped outside an element
## and not after brakes). The piece to show is TrackArea.cure(...)["segment"].
static func cure_words(park: Park, ride_id: int, ticks: int = 0) -> String:
	var cure: Dictionary = TrackArea.cure(park, ride_id, ticks)
	if str(cure.get("cure", "")) == "brake_slow":
		return brake_slow_words(str(cure.get("brakes", "")), int(cure.get("segment", -1)) + 1)
	if str(cure.get("cure", "")) != "element_slow":
		return ""
	var r: Ride = park.rides.ride(ride_id)
	var at: int = int(cure.get("segment", -1))
	if r == null or r.track == null or at < 0 or at >= r.track.segments.size():
		return ""
	var piece: TrackPiece = TrackCatalog.piece(r.track.segments[at].piece)
	return too_slow_words(piece.element if piece != null else "", float(cure.get("more_height", 0.0)))


## A wall piece (F26) tapped where there is no wall.
const NO_WALL: String = "Needs a wall. Build one first, then hang it on."


static func reason(park: Park, result: CommandResult) -> String:
	if result == null:
		return "Can't do that here."
	if result.ok:
		return ""
	var d: Dictionary = result.data
	var code: String = result.error
	# A path stroke lists each refused piece under "tiles": say why the first is.
	if d.get("tiles") is Array and not (d["tiles"] as Array).is_empty() and (d["tiles"] as Array)[0] is Dictionary:
		var first: Dictionary = (d["tiles"] as Array)[0]
		code = str(first.get("error", code))
		d = first
	# A world blocker can arrive whole under "blocker".
	if d.get("blocker") is Dictionary:
		var b: Dictionary = d["blocker"]
		var bkind: int = int(b.get("kind", -1))
		if bkind < 0:
			code = str(b.get("reason", code))
		else:
			d = d.duplicate()
			d["kind"] = bkind
			d["id"] = int(b.get("id", 0))
			d["from"] = int(b.get("from", 0))
			# The command's own "name" is the piece being built, never what
			# is in the way: only the blocker's name may be said.
			d.erase("name")
			if b.has("name"):
				d["name"] = str(b["name"])
			if code.is_empty() or code == "bad_value":
				code = "blocked"
	match code:
		"no_cash", "cash":
			if park.finance != null and not park.finance.enabled:
				return "Not enough money."
			var cost: int = int(d.get("cost", result.cost))
			var cash: int = int(d.get("cash", park.finance.cash if park.finance != null else 0))
			return "Costs %s. You have %s." % [money(cost), money(cash)]
		"blocked":
			if not d.has("kind"):
				return "Something is in the way there."
			var what: String = str(d["name"]) if d.has("name") and d.has("kind") else object_name(park, int(d.get("kind", -1)), int(d.get("id", 0)))
			if d.has("from") or d.has("height"):
				return "Blocked by %s at %d m." % [what, int(d.get("height", d.get("from", 0)))]
			return "Blocked by %s." % what
		"clearance", "too_close":
			var near: String = object_name(park, int(d.get("kind", -1)), int(d.get("id", 0)))
			return "Too close to %s: this needs %d m of space, there is %d m." % [near, int(d.get("need", 0)), int(d.get("have", 0))]
		"own_track":
			# No piece number: nobody counts pieces. Where it is, is shown on the ghost.
			return "The track would run into itself here. Turn the other way, or take pieces off the end."
		"not_owned":
			if bool(d.get("pushed", false)):
				return "The slope would spread onto land the park doesn't own. Try a smaller step, or land farther in."
			return "Not your land. Buy it with the Land tool."
		"ground":
			return _ground_reason(park, d)
		"cuts":
			var cut: String = _thing(park, d)
			if d.has("height"):
				return "The new ground would cut into %s at %d m." % [cut, int(d["height"])]
			return "The new ground would cut into %s." % cut
		"needs_water":
			return "%s needs water. Remove it first, or drain somewhere else." % _capital(_thing(park, d))
		"not_for_sale":
			if bool(d.get("owned", false)):
				return "The park owns that land already."
			return "That land isn't for sale."
		"cannot_sell":
			return "Land can't be sold."
		"no_change":
			return "That changes nothing."
		"off_map":
			return "Outside the park map."
		"too_long":
			return "The track would get too long."
		"too_high":
			if d.has("top"):
				return "Land can't go higher than %d m." % int(d["top"])
			if d.has("max"):
				return "Too high: this coaster can reach %d m above its lowest point." % int(d["max"])
			return "Too high here."
		"terrain":
			return "The ground is in the way here. Go a little higher."
		"too_deep", "bedrock":
			return "Too deep: nothing can go below the bottom of the map."
		"water":
			if d.has("kind"):
				return "The water would reach %s. Paths and rides need 1 m above the water." % _thing(park, d)
			return "Too close to the water: it needs 1 m above it."
		"ride_open":
			var ride: Ride = park.rides.ride(int(d.get("ride", d.get("id", 0))))
			return "Close %s to change its track." % (ride.name if ride != null and not ride.name.is_empty() else "the ride")
		"piece_limit":
			return "This ride has reached 600 pieces."
		"one_photo", "photo_twice":
			return "This ride already has a photo section."
		"station_length":
			return "Stations are 2 to 12 tiles long."
		"bad_design":
			return str(d["text"]) if d.has("text") and not str(d["text"]).is_empty() else "That design can't be built."
		"station_limit":
			return "This ride has %d stations already. That is the most it can have." % int(d.get("max", 4))
		"research":
			if d.has("name"):
				return "Needs research: %s." % str(d["name"])
			return "Needs research."
		"not_in_park", "not_available":
			if d.has("name"):
				return "Not available in this park: %s." % str(d["name"])
			return "Not available in this park."
		"too_tall":
			return "Too tall here: %d m left." % int(d.get("left", 0))
		"queue_line", "queue_branch":
			return "A queue can only connect in a line."
		"other_queue":
			return "That's the queue for %s. Go around it." % str(d.get("name", "another ride"))
		"slope", "too_steep":
			return "Too steep here for that."
		"no_path":
			return "It needs to touch a path."
		"unknown_id":
			return "That isn't there any more."
		"in_use", "has_paid", "undo_blocked":
			return "Guests have used it since, so it stays."
		"blocks_too_close":
			var fits: int = int(d.get("max", 1))
			return "Room for %d %s now. Block brakes need a train's length between them, and after the station." % [fits, "train" if fits == 1 else "trains"]
		"too_low":
			return "Too low: nothing can go below the bottom of the map."
		"below_ground":
			return "Too low: riders upside down would hit the ground. Build it higher."
		"no_sky":
			return "A launch pad needs open sky above it."
		"too_many_pads":
			return "The park has the most launch pads it can hold: %d." % Fireworks.MAX_PADS
		"too_many_shows":
			return "The park has %d shows already. Delete one first." % Fireworks.MAX_SHOWS
		"show_running":
			return "That show is running now. Change it after it ends."
		"too_many_cues":
			return "A show holds %d fireworks at most." % Fireworks.MAX_CUES
		"bad_cue":
			return "That firework can't go off at that height." if str(d.get("field", "")) == "height" else "That firework can't be added."
		"not_a_pad":
			return "Fireworks need a launch pad. Build one from Scenery."
		"cues_past_end":
			return "Fireworks that come after the end of that music: %d. Move or delete them first." % int(d.get("count", 1))
		"no_slot":
			return "That show is gone."
		"slot_taken":
			return "There is a show in that place already."
		"exists":
			return "That's already built."
		"occupied":
			if d.has("face"):
				var blocker: Dictionary = d["blocker"] if d.get("blocker") is Dictionary else {}
				var held: String = "the %s" % str(blocker["name"]) if blocker.has("name") else "another piece"
				return "This side of the wall is taken by %s. Tap the other side, or Turn." % held
			if d.has("edge") and d.has("level"):
				return "There is a piece on this edge at that level already."
			return "Something is already there."
		"track_gap":
			return "There is a gap in the track. Close it in the builder."
		"gap_far_end":
			return "Build on from the near end of the gap, then tap Finish it for me."
		"built_backward":
			return "This part was built backward from the station. Take it out from here to its end."
		"open_end":
			return "On a track that is not closed, take pieces out from here to the open end."
		"station":
			return "The station stays. Pick pieces of track."
		"no_photo":
			return "This needs an on-ride photo piece on the track. Build one first."
		"not_style":
			return "This coaster has no cars of that kind."
		"no_wall":
			return NO_WALL
		"path_link":
			return "A path goes through here. Use a door."
		"door":
			var way_in: String = str(d["name"]) if d.has("name") else (object_name(park, int(d["kind"]), int(d.get("id", 0))) if d.has("kind") else "")
			if not way_in.is_empty():
				return "This is the way in to %s. Use a door." % way_in
			return "This is a way in. Use a door."
		"on_cap":
			var cap: String = str(d["name"]) if d.has("name") else (object_name(park, int(d["kind"]), int(d.get("id", 0))) if d.has("kind") else "")
			if not cap.is_empty():
				return "Nothing can stand on %s. Take it down first." % cap
			return "Nothing can stand on a top piece. Take it down first."
		"empty":
			return "There's nothing there."
		"road":
			return "That's the public road. It can't be changed."
		"queue_item":
			return "Only queue items go on a queue."
		"needs_queue":
			return "That goes on a queue, not a path."
		"changed":
			return "It has changed since, so it can't be put back."
		"gone":
			return "That can't be brought back any more."
		"not_beside":
			return "It has to touch the ride."
		"not_level":
			# An entrance or exit: level with its station, on a plinth over ground up to "most" meters lower.
			if d.has("most") and int(d.get("top", 0)) > int(d.get("needed", 0)):
				return "The ground there is higher than the station."
			if d.has("most"):
				return "The ground there is too far below the station. An entrance or exit can stand at most %d m above the ground." % int(d["most"])
			return "The ground there isn't at the ride's height." if d.has("needed") else "The ground isn't flat there."
		"no_shore":
			return "A dock goes on the shore, facing the water."
		"shore_high":
			return "The shore is too high above the water here: %d m. A dock can stand %d m above it at most." % [int(d.get("drop", 0)), int(d.get("max", 1))]
		"water_small":
			return "The water is too small for boats: %d tiles, it needs %d." % [int(d.get("tiles", 0)), int(d.get("need", 24))] if d.has("need") else "The water is too small for boats."
		"water_blocked":
			return "Something is in the water in front of the dock."
		"demolishing":
			return "That ride is waiting to be demolished."
		"not_demolishing":
			return "That ride isn't waiting to be demolished."
		"not_closed":
			var closing: Ride = park.rides.ride(int(d.get("ride", d.get("id", 0)))) if park.rides != null else null
			return "Close %s first." % (closing.name if closing != null and not closing.name.is_empty() else "the ride")
		"gate":
			if d.has("kind"):
				return "The park gate is in the way."
			return "The park gate has to stay."
		"not_empty":
			return "Wait for the riders to get off first."
		"not_complete":
			return "Close the circuit first."
		"not_open":
			return "The ride isn't open."
		"exit_cut_off":
			return exit_cut_off_text(int(d.get("station", 0)))
		"not_tracked":
			return "That ride has no track."
		"not_editing":
			return "That only works in the scenario editor."
		"map_in_use":
			return "Choose the map size before you change the map. Start a new scenario to pick another size."
		"not_edge":
			# The scenario editor's arrival point, or an item that is not a
			# wall or fence asked to stand on a tile's edge.
			if d.has("def"):
				return "Only walls and fences go on a tile's edge."
			return "Put the arrival point on a road tile at the edge of the map."
		# The same words as UiText.PROBLEMS, which panels fall back on: a
		# player reads one sentence for one refusal, from a tool or a panel.
		"price_fixed":
			return "That price is set by how this park charges."
		"not_crashed":
			return "It has not crashed."
		"wrong_kind":
			return "That is for another kind of staff."
		"full":
			return "This edge is already built as high as it goes."
		"no_support":
			# A roof (no edge) the walls do not carry at the level asked.
			if not d.has("edge") and d.has("level"):
				return "No walls carry a roof here at level %d. A roof needs a wall on both sides of it, along its row or its column, at most 12 tiles apart." % int(d["level"])
			return "This piece needs another one under it. Build the lower piece first."
		"holds_up":
			if _is_roof(park, int(d.get("above", 0))):
				return "A roof stands on this wall. Take the roof down first."
			return "Something is built on top of this. Take the top piece down first."
		"wall":
			return wall_text(park, d)
		"no_road":
			return "Lay the road there first, then mark where guests arrive."
		"road_inside":
			return "Keep the public road outside the park's land."
		"bad_goal":
			return "Check the goal: one of its numbers is out of range."
		"not_for_type":
			return "This ride can't do that."
		"not_shuttle":
			return "Only a shuttle track is finished this way."
		"shuttle_no_front", "shuttle_front_climb", "shuttle_no_back", "shuttle_back_climb":
			return "A shuttle needs a steep spike at each end of the station."
		"shuttle_closed":
			return "The two ends meet. A shuttle needs two spikes that stay apart: take a piece off."
		"no_launch":
			return "Add a launch: tap Extras, choose Launch, then build a straight."
		"fx_underground":
			return "Jets and confetti need open air. That piece would be under the ground here."
		"overhaul":
			return "The ride is being overhauled. Wait until it is done."
		"broken":
			return "The ride is broken down. Wait for the mechanic first."
		"testing":
			return "The ride is testing. Wait for the test to end."
		"crashed":
			return "The ride crashed. Clear it first."
		"too_young":
			return "The ride is only %d months old. Overhauls start at %d months." % [int(d.get("age", 0)), int(d.get("need", 0))]
		"not_extra":
			return "This ride can't take that extra."
		"has_extra":
			return "The ride has that extra already."
		"extras_full":
			return "The ride has as many extras as it can take. Take one off first."
		"one_tilt":
			return "A ride takes one tilt piece, and this one has it."
		"tilt_train_long":
			return "The trains are too long for a tilt piece. Use shorter trains first."
		"trains_need_block":
			return "More trains need a block brake. The most it can run now is %d." % int(d.get("max", 1))
		"trains_need_block_research":
			var research_line: String = "More trains need a block brake, and that is not researched yet. The most it can run now is %d." % int(d.get("max", 1))
			return research_line + (" Another lift would make room for one more." if bool(d.get("lift", false)) else "")
		"trains_need_lift":
			return "More trains need another lift. The most it can run now is %d." % int(d.get("max", 1))
		"engineer_stale":
			return "The ride changed since the engineer looked. Ask the engineer again."
		"not_a_sign":
			return "Only a sign or a poster takes words."
		"not_paintable":
			return "This one can't be painted in those colors."
		"not_counter":
			return "This stall can't take a second counter."
		"has_counter":
			return "This stall has its second counter already."
		"bad_value", "bad_key", "bad_name", "bad_command":
			return "That isn't allowed."
		"not_built", "unknown_command":
			return "That isn't working yet."
		_:
			return "Can't do that here."


## A refusal of moving a ride (RideMove), in words. The codes a move shares
## with other commands get the move's own sentence where the plain one would
## not fit; the rest are reason()'s.
static func move_reason(park: Park, result: CommandResult) -> String:
	if result == null or result.ok:
		return reason(park, result)
	var d: Dictionary = result.data
	var ride: Ride = park.rides.ride(int(d.get("ride", 0))) if park != null and park.rides != null else null
	var called: String = ride.name if ride != null and not ride.name.is_empty() else "the ride"
	match result.error:
		"no_change":
			return "It is there already. Drag it to its new place, or tap Turn."
		"not_for_type":
			return "A boat hire can't be moved. Build a new one where you want it."
		"not_closed":
			return "Close %s first. Its guests leave, then you can move it." % called
		"not_empty":
			return "Wait for the riders to get off, then move it."
		"testing":
			return "Wait for the test to end, then move it."
		"demolishing":
			return "%s is waiting to be demolished. Keep it first." % _capital(called)
		"too_high":
			if int(d.get("index", -1)) == 0 and d.has("max"):
				return "Too high: the station can be at most %d m up." % int(d["max"])
		"changed":
			return "It has changed since it moved, so it can't go back."
		"undo_blocked":
			return "Guests have ridden it since it moved, so it stays."
	return reason(park, result)


## Why a ride can't open when an exit path leads nowhere. station is the
## ride's station, 0 for the first (RideStore.exit_problem).
static func exit_cut_off_text(station: int) -> String:
	if station > 0:
		return "Guests can't get out: the exit path of station %d doesn't lead to the park gate. Join it to the paths first." % (station + 1)
	return "Guests can't get out: the exit path doesn't lead to the park gate. Join it to the paths first."


## The words on the one tap button that joins a ride to the paths and opens
## it (RideLink.plan, then ride_open), for the first station not joined yet.
static func connect_label(park: Park, ride: Ride) -> String:
	var g: Dictionary = RideLink.gates_of(ride, int(RideLink.first_problem(park, ride).get("station", 0)))
	var e: bool = (g["entrance"] as Vector2i).x >= 0
	var x: bool = (g["exit"] as Vector2i).x >= 0
	if not e and not x:
		return "Place entrance and exit, connect, open"
	if not e:
		return "Place entrance, connect, open"
	if not x:
		return "Place exit, connect, open"
	return "Connect and open"


## The news line when an open ride closed by itself because its paths were
## cut (the "ride.cut_off" event: its "problem" and "station").
static func ride_cut_off_news(ride_name: String, problem: String, station: int) -> String:
	var where: String = " at station %d" % (station + 1) if station > 0 else ""
	match problem:
		"entrance_not_connected":
			return "%s closed: no queue joins its entrance to a path any more." % ride_name
		"exit_not_connected":
			return "%s closed: its exit has no path any more%s. Riders were let out on the nearest path." % [ride_name, where]
		_:
			return "%s closed: its exit path%s no longer leads to the park gate. Riders were let out on the nearest path." % [ride_name, where]


## The thing a land refusal names: its own name, or "a path", "scenery"...
static func _thing(park: Park, d: Dictionary) -> String:
	if d.has("name"):
		return str(d["name"])
	return object_name(park, int(d.get("kind", -1)), int(d.get("id", 0)))


static func _capital(text: String) -> String:
	return text if text.is_empty() else text[0].to_upper() + text.substr(1)


## Something rests on the ground where the land would move (DESIGN 5.3). The
## park's own trees and scenery are free to remove (ECONOMY 2.6), so say so.
static func _ground_reason(park: Park, d: Dictionary) -> String:
	var what: String = _capital(_thing(park, d))
	if int(d.get("kind", -1)) == World.EL_SCENERY:
		var item: Dictionary = park.world.scenery_item(int(d.get("id", 0)))
		if bool(item.get("scen", false)):
			return "%s is in the way. Demolish removes the park's own trees and scenery for free." % what
		return "%s is in the way. Demolish it first, or pick land around it." % what
	if not d.has("kind"):
		return "Something stands on that land, so it can't move."
	return "%s stands on that land, so it can't move. Pick land around it." % what


## Line shown when a command is refused, with the cost when there is one.
## "Clears 3 trees." when a placing check passes through the map's own trees
## and plants (TreeClearing: "trees" in the result's data), else "".
static func clears(result: CommandResult) -> String:
	if result == null or not result.ok:
		return ""
	var n: int = int(result.data.get("trees", 0))
	if n <= 0:
		return ""
	return "Clears %s." % count(n, "tree", "trees")


static func cost_line(park: Park, result: CommandResult) -> String:
	if result == null or not result.ok:
		return reason(park, result)
	if park.finance != null and not park.finance.enabled:
		return ""
	if result.refund > 0 and result.cost == 0:
		return "Refund %s" % money(result.refund)
	return money(result.cost)
