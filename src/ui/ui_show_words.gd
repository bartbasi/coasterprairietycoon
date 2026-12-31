# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiShowWords
extends RefCounted
## Plain words, colors and small reads for the fireworks show editor and the
## VIP page. Reads the park, never changes it.

## The swatch of each firework color on screen: the fill, and the text that
## sits on it. Each pair reaches 4.5 to 1 (tests/ui/test_show_words.gd). The
## color's name or its mark (UiShowIcons.MARKS) is always shown with it, so
## color is never the only signal (UX 15.1).
const SWATCH: Dictionary[String, Color] = {
	"red": Color("d42b3a"), "gold": Color("ffd02e"), "green": Color("63bf4b"),
	"blue": Color("2b5be3"), "violet": Color("8450e6"), "white": Color("ffffff"),
}
const SWATCH_TEXT: Dictionary[String, Color] = {
	"red": Color("ffffff"), "gold": UiTheme.INK, "green": UiTheme.INK,
	"blue": Color("ffffff"), "violet": Color("ffffff"), "white": UiTheme.INK,
}
## One letter for each height, printed on a cue.
const HEIGHT_LETTERS: Dictionary[String, String] = {"ground": "G", "low": "L", "mid": "M", "high": "H"}
## What each effect looks like, one short line for the chip's long press.
const EFFECT_BLURBS: Dictionary[String, String] = {
	"peony": "A round burst.", "ring": "A flat ring.", "willow": "A burst that droops and hangs.",
	"crackle": "A burst of small flashes.", "comet": "One bright trail rising.",
	"palm": "Thick arms with trails.", "strobe": "Slow blinking points.", "fountain": "Sparks from the ground.",
}


## Text size and background pairs the editor uses, for the contrast test.
static func pairs() -> Array[Array]:
	var out: Array[Array] = []
	for color: String in SWATCH:
		out.append([SWATCH_TEXT[color], SWATCH[color]])
	return out


## A width in dp for a chip with a word. A chip that grows past 1.85 times its
## height puts the icon beside the word, so that icon needs room too.
static func fit_width(text: String, sp: float = 12.0, extra_dp: float = 18.0, min_dp: float = 64.0, with_icon: bool = true) -> float:
	var px: float = UiFont.regular().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiScale.sp(sp)).x
	var w: float = px / maxf(UiScale.k, 0.01) + extra_dp
	if with_icon and w >= 1.85 * 48.0:
		w += 52.0
	return maxf(min_dp, w)


static func effect_name(effect: String) -> String:
	var at: int = Fireworks.EFFECTS.find(effect)
	return Fireworks.EFFECT_NAMES[at] if at >= 0 else effect.capitalize()


static func color_name(color: String) -> String:
	var at: int = Fireworks.COLORS.find(color)
	return Fireworks.COLOR_NAMES[at] if at >= 0 else color.capitalize()


static func height_name(height: String) -> String:
	var at: int = Fireworks.HEIGHTS.find(height)
	return Fireworks.HEIGHT_NAMES[at] if at >= 0 else height.capitalize()


## "Peony, Gold, High" for a cue or a brush.
static func cue_words(effect: String, color: String, height: String) -> String:
	return "%s, %s, %s" % [effect_name(effect), color_name(color), height_name(height)]


## The heights an effect allows, as words: "Low, Mid, High".
static func heights_of(effect: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for h: String in Fireworks.HEIGHTS:
		if Fireworks.effect_allows(effect, h):
			names.append(height_name(h))
	return ", ".join(names)


## The nearest height an effect allows to the one asked for. Mid first.
static func fit_height(effect: String, height: String) -> String:
	if Fireworks.effect_allows(effect, height):
		return height
	for h: String in ["mid", "high", "low", "ground"]:
		if Fireworks.effect_allows(effect, h):
			return h
	return height


## Milliseconds as "0:12.5" (tenths only when they are not zero).
static func clock_text(ms: int) -> String:
	var whole: int = maxi(0, ms)
	var seconds: int = whole / 1000
	var tenths: int = (whole % 1000) / 100
	var text: String = "%d:%02d" % [seconds / 60, seconds % 60]
	if tenths != 0:
		text += ".%d" % tenths
	return text


## Whole seconds as "1 min 30 s".
static func length_text(seconds: int) -> String:
	return UiKit.duration(seconds)


## One line about a music track: "120 beats a minute, 1 min".
static func track_line(track: ShowTrackDef) -> String:
	return "%d beats a minute, %s" % [track.tempo_bpm, length_text(track.length_s)]


## When a schedule runs, in words.
static func schedule_line(schedule: int) -> String:
	match schedule:
		1:
			return "Every night, 15 s after dark."
		2:
			return "Every 2nd night, 15 s after dark."
		3:
			return "Every 4th night, 15 s after dark."
	return "Never. It is saved and waits."


## True when the park can use fireworks: the scenario lets the player build a
## launch pad (or it waits on research) or the park already has a show or a
## pad. Pure.
static func usable(park: Park) -> bool:
	if park == null or park.day_night == null:
		return false
	var fw: Fireworks = park.day_night.fireworks
	if not fw.slots().is_empty() or fw.runs_total > 0:
		return true
	if park.defs != null and park.defs.scenery_item(Fireworks.LAUNCH_PAD) == null:
		return false
	if not Fireworks.pad_ids(park).is_empty():
		return true
	return UiCatalog.offered(park, Fireworks.LAUNCH_PAD) and not UiCatalog.locked(park, Fireworks.LAUNCH_PAD)


## True when the player may place a launch pad now.
static func can_place_pad(park: Park) -> bool:
	if park == null or park.defs == null or park.defs.scenery_item(Fireworks.LAUNCH_PAD) == null:
		return false
	return RideArea.is_available(park, Fireworks.LAUNCH_PAD)


## The cash a fill may spend: the park's cash with money on, else no limit (-1).
static func cash_limit(park: Park) -> int:
	if park == null or not park.finance.enabled:
		return -1
	return maxi(0, park.finance.cash)


## The sentence for a refused fireworks command. Falls back to the common words.
static func problem(park: Park, outcome: CommandResult) -> String:
	var data: Dictionary = outcome.data
	match outcome.error:
		"too_many_shows":
			return "You can keep %d shows. Delete one first." % Fireworks.MAX_SHOWS
		"too_many_cues":
			return "A show holds up to %d fireworks." % Fireworks.MAX_CUES
		"show_running":
			return "That show is going up in the park right now. Change it when it ends."
		"cues_past_end":
			return "%d fireworks come after the end of that music. Move or delete them first." % int(data.get("count", 0))
		"not_a_pad":
			return "That launch pad is gone."
		"no_slot":
			return "That show is gone."
		"no_change":
			return "Nothing changed."
		"bad_cue":
			if str(data.get("field", "")) == "height":
				return "%s cannot burst that high or low." % effect_name(str(data.get("effect", "")))
			return "That firework is not allowed."
		"unknown_id":
			return "That is gone."
	return UiText.result(park, outcome)


# The VIP's wishes ---------------------------------------------------------------

## A ride category as words in a sentence.
static func category_words(category: String) -> String:
	match category:
		"coaster":
			return "coaster"
		"gentle":
			return "gentle ride"
		"thrill":
			return "thrill ride"
		"water":
			return "water ride"
		"transport":
			return "transport ride"
	return "ride" if category.is_empty() else category.replace("_", " ")


## One wish in plain words. d is one entry of VipVisit.info()["demands"].
static func wish_text(park: Park, d: Dictionary) -> String:
	match str(d.get("kind", "")):
		"ride":
			var need: int = int(d.get("excitement", 0))
			var text: String = "Ride a %s" % category_words(str(d.get("category", "")))
			if need > 0:
				text += " with excitement %s or more" % UiKit.rating(need)
			return text + "."
		"eat":
			var stall: StallDef = park.defs.stall(str(d.get("item", ""))) if park != null and park.defs != null else null
			if stall != null:
				return "Buy something at the %s." % stall.name
			return "Buy something to eat or drink."
		"clean":
			return "Walk where there is no litter or mess."
		"queue":
			return "Never wait more than %s in a line." % UiKit.duration(VipVisit.QUEUE_LIMIT_S)
		"watch", "fireworks":
			return "Watch a fireworks show."
	return "A wish we could not read."


## The word, the icon and the sentence part for a wish state. The shape and the
## word say it, not the color: Open is a ring, Met a tick, Failed a cross.
static func wish_state(state: String) -> Dictionary:
	match state:
		"met":
			return {"word": "Met", "icon": &"check"}
		"failed":
			return {"word": "Failed", "icon": &"no"}
	return {"word": "Open", "icon": &"wish_open"}


## The result of the last visit in words.
static func result_text(result: String, met: int, total: int) -> String:
	match result:
		"praise":
			return "The VIP loved your park. More guests come for a while."
		"snub":
			return "The VIP left unhappy. Fewer guests come for a while."
		"nothing":
			if total > 0:
				return "The VIP left. %d of %d wishes came true. Nothing changed." % [met, total]
			return "The VIP left. Nothing changed."
	return ""


## "Day 3 of June" for a tick.
static func date_of(park: Park, tick: int) -> String:
	var clock: SimClock = SimClock.new()
	clock.start_month = park.clock.start_month
	clock.tick = maxi(0, tick)
	return UiKit.long_date(clock)


## How far off a tick is, in days: "in 2 days", "today", "tomorrow".
static func days_until(park: Park, tick: int) -> String:
	var left: int = tick - park.clock.tick
	if left <= 0:
		return "now"
	var days: int = (left + SimClock.TICKS_PER_DAY - 1) / SimClock.TICKS_PER_DAY
	if days <= 1:
		return "in less than a day"
	return "in %d days" % days


## True when the VIP page has something to show: a visit is announced or under
## way, or one has finished. Pure.
static func vip_relevant(park: Park) -> bool:
	if park == null or park.vip == null:
		return false
	var info: Dictionary = park.vip.info()
	return str(info["phase"]) != "none" or not str(info["last_result"]).is_empty()
