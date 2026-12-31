# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSettings
extends RefCounted
## The player's settings (UX 10.5, the ones the beta has). Read and written
## through SaveStore as a plain dictionary. A bad value falls back to its default.

const TEXT_SIZES: PackedInt32Array = [100, 125, 150, 175, 200]
## The Graphics levels, in the order of ViewQuality.Level.
const GRAPHICS_AUTO: int = 0
const GRAPHICS_HIGH: int = 1
const GRAPHICS_LOW: int = 2
const GRAPHICS_NAMES: PackedStringArray = ["Auto", "High", "Low"]
const GRAPHICS_WORDS: PackedStringArray = [
	"Starts at High. Changes to Low by itself if the game runs slowly.",
	"The full picture: sharp shadows and smooth edges.",
	"Smaller shadows, no edge smoothing and fewer sparks. For slower phones.",
]

## The mix of default volumes. It is saved with the settings, so a file from an
## older mix can be told apart.
const MIX: int = 2
const MUSIC_DEFAULT: float = 0.55
## The default of the first mix. Every setting is saved at once, so an older file
## holds this number even when the player never touched the slider.
const MUSIC_FIRST_MIX: float = 0.25

static var music: float = MUSIC_DEFAULT
static var effects: float = 0.8
static var crowd: float = 0.7
static var text_percent: int = 100
## True puts Build and the main tools on the left (UX 10.5).
static var mirror: bool = false
static var reduce_motion: bool = false
## How much the park view draws: 0 Auto, 1 High, 2 Low (ParkView.set_quality).
static var graphics: int = GRAPHICS_AUTO
## Test builds only: every campaign park is open without winning first (Bart,
## 2026-12-23). On by default there. A release build never reads it.
static var open_all_parks: bool = true
## True swaps the overlay colors for a high contrast set (DESIGN 21.5). The
## patterns, icons and numbers stay the same.
static var high_contrast: bool = false
## Off by default: the game pauses itself when a ride breaks down.
static var pause_on_breakdown: bool = false
## The next step line (UX 7.7). On by default.
static var show_next_steps: bool = true
## Mouse edge scrolling, Windows only (UX 2.4). Off by default.
static var edge_scroll: bool = false
## Ids of the news kinds the player muted (UiNewsKinds). Objective and crash
## news cannot be muted.
static var muted_news: PackedStringArray = PackedStringArray()
## Tips that were said once and are not said again, by id. A few words each.
static var tips_seen: PackedStringArray = PackedStringArray()
## Tests and the screenshot tool turn this off so they never touch the real file.
static var persist: bool = true
## How many tip marks are kept.
const MAX_TIPS: int = 48


## Reads the saved settings. Anything missing or out of range keeps its default.
static func load_all() -> void:
	apply(SaveStore.load_settings() if persist else {})


## Takes a settings dictionary, one value at a time. A value of the wrong type
## or out of range is ignored.
static func apply(data: Dictionary) -> void:
	if data.has("mix") or not is_equal_approx(_level(data, "music", music), MUSIC_FIRST_MIX):
		music = _level(data, "music", music)
	effects = _level(data, "effects", effects)
	crowd = _level(data, "crowd", crowd)
	var size_value: Variant = data.get("text_size")
	if (size_value is float or size_value is int) and is_finite(float(size_value)) and float(size_value) == floorf(float(size_value)):
		var percent: int = int(size_value)
		if TEXT_SIZES.has(percent):
			text_percent = percent
	if data.get("mirror") is bool:
		mirror = data["mirror"]
	if data.get("reduce_motion") is bool:
		reduce_motion = data["reduce_motion"]
	var graphics_value: Variant = data.get("graphics")
	if (graphics_value is float or graphics_value is int) and is_finite(float(graphics_value)) and float(graphics_value) == floorf(float(graphics_value)):
		var level: int = int(graphics_value)
		if level >= GRAPHICS_AUTO and level <= GRAPHICS_LOW:
			graphics = level
	if data.get("open_all_parks") is bool:
		open_all_parks = data["open_all_parks"]
	if data.get("high_contrast") is bool:
		high_contrast = data["high_contrast"]
	if data.get("pause_on_breakdown") is bool:
		pause_on_breakdown = data["pause_on_breakdown"]
	if data.get("edge_scroll") is bool:
		edge_scroll = data["edge_scroll"]
	if data.get("show_next_steps") is bool:
		show_next_steps = data["show_next_steps"]
	var muted_value: Variant = data.get("muted_news")
	if muted_value is Array:
		muted_news = PackedStringArray()
		var known: PackedStringArray = UiNewsKinds.ids()
		for item: Variant in muted_value as Array:
			if item is String and known.has(item) and not muted_news.has(item):
				muted_news.append(item)
	var tips_value: Variant = data.get("tips_seen")
	if tips_value is Array:
		tips_seen = PackedStringArray()
		for item: Variant in tips_value as Array:
			if item is String and not (item as String).is_empty() and (item as String).length() <= 64 and not tips_seen.has(item) and tips_seen.size() < MAX_TIPS:
				tips_seen.append(item)
	apply_scale()


static func save_all() -> void:
	if not persist:
		return
	SaveStore.save_settings({
		"mix": MIX, "music": music, "effects": effects, "crowd": crowd, "text_size": text_percent,
		"mirror": mirror, "reduce_motion": reduce_motion, "graphics": graphics, "open_all_parks": open_all_parks,
		"tips_seen": Array(tips_seen), "high_contrast": high_contrast, "pause_on_breakdown": pause_on_breakdown,
		"edge_scroll": edge_scroll, "muted_news": Array(muted_news), "show_next_steps": show_next_steps,
	})


## True when edge scrolling is on and this is a desktop with a mouse.
static func edge_scroll_active() -> bool:
	return edge_scroll and OS.get_name() == "Windows"


## True when this tip was said before.
static func tip_seen(id: String) -> bool:
	return tips_seen.has(id)


## Remembers a tip, so it is not said again. Saved at once.
static func mark_tip(id: String) -> void:
	if id.is_empty() or id.length() > 64 or tips_seen.has(id):
		return
	if tips_seen.size() >= MAX_TIPS:
		tips_seen.remove_at(0)
	tips_seen.append(id)
	save_all()


static func apply_scale() -> void:
	UiScale.text_scale = float(text_percent) / 100.0
	UiScale.reduce_motion = reduce_motion
	# Water, chasing bulbs and swaying trees calm down with the rest.
	ModelStyle.set_motion(0.3 if reduce_motion else 1.0)


## Opens every campaign park in a test build when the switch is on. A release
## build always keeps the groups locked until they are won.
static func apply_test_build(test_build: bool = OS.is_debug_build()) -> void:
	CampaignProgress.open_all = test_build and open_all_parks


## Sends the volumes to the audio director.
static func apply_audio(audio: AudioDirector) -> void:
	if audio == null:
		return
	audio.set_volume("music", music)
	audio.set_volume("rides", effects)
	audio.set_volume("ui", effects)
	audio.set_volume("crowd", crowd)


static func _level(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key)
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0.0, 1.0)
	return fallback
