# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name AudioDirector
extends Node
## Music, crowd, ride, weather and water sounds, all synthesized in code. Reads
## the park and never changes it. The "listener" is a point: the park camera's
## focus, or the rider's eye on the ride camera.

const BUS_NAMES: Dictionary[String, String] = {
	"music": "Music", "rides": "Rides", "crowd": "Crowd", "ui": "UI",
}
const DEFAULT_LEVELS: Dictionary[String, float] = {
	"music": 0.55, "rides": 0.8, "crowd": 0.7, "ui": 0.8,
}
## Voice caps. Nothing plays beyond these.
const MAX_LOOP_VOICES: int = 8
const MAX_UI_VOICES: int = 4
const MAX_CHEER_VOICES: int = 3
## Firework sounds playing at once. A new one that finds none free is dropped.
const MAX_FW_VOICES: int = 8
## Firework sounds waiting for their moment (the burst comes after the climb).
const MAX_FW_PENDING: int = 24
## Seconds between ride and crowd checks.
const RIDE_INTERVAL: float = 0.1
const CROWD_INTERVAL: float = 0.5
## Pause between tunes, in seconds. Silence is part of the music.
const MUSIC_GAP_MIN: float = 20.0
const MUSIC_GAP_MAX: float = 40.0
## Metres per tile, as in the world.
const TILE_M: float = 4.0
## The listener hears this far on the ride camera: 1600 / 32 = 50 m.
const RIDE_ZOOM: float = 32.0
## Game seconds weather sounds take to fade in or out.
const AMBIENT_FADE_GAME_S: float = 8.0
## Real seconds after a park opens in which ambience may fade in even while paused.
const SETTLE_S: float = 4.0
## Ticks per game second, as in SimClock.
const TICKS_PER_S: float = 20.0

## Ambient voice slots.
const AMB_RAIN: int = 0
const AMB_WIND: int = 1
const AMB_HUSH: int = 2
const AMB_BIRDS: int = 3
const AMB_CRICKETS: int = 4
const AMB_FOUNTAIN: int = 5
const AMB_FALL: int = 6
## Seconds in which a second win or refusal sound is left out, after the fanfare or the two notes of a lost park.
const WIN_QUIET_S: float = 10.0
## How long the music stays lower after a fanfare, in seconds.
const FANFARE_DUCK_S: float = 4.0
## Ride music (FEATURES F3). Ride.music is -1 for none, else 0 to 5. At most two ride tunes play, the two
## nearest the middle of the screen, only when zoomed in this far or closer, and never at 2x or 4x speed.
const RM_VOICES: int = 2
const RM_MIN_ZOOM: float = 30.0
const RM_GAIN: float = 0.45
const RM_FADE_S: float = 1.2
const RM_EVICT_S: float = 3.0
## One-off sounds (a firework show, the story ride) are let go after this long without being heard. They come
## back from the cache on the device when they are needed again.
const IDLE_EVICT_S: float = 120.0
## The motor loops of the newer ride families are let go sooner. They are asked for only when a ride is heard.
const FAMILY_EVICT_S: float = 30.0
## Track looks of coasters that are launched: the whine rises with the launch.
const LAUNCH_LOOKS: PackedStringArray = ["launch", "superbike_track", "twin_spike_rail", "storm_rail", "cloud_spine"]
## Path nodes looked at in one pass when searching for misters.
const MISTER_SLICE: int = 150
## Scenery items looked at in one pass when searching for water, clocks and farms.
const SCAN_SLICE: int = 150
const IDLE_NAMES: PackedStringArray = [
	"fw_whistle", "fw_thump", "fw_thump_far", "fw_crackle", "fw_comet", "fw_fountain", "fw_shimmer", "fw_ticks",
	"story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns",
]
const RM_DUCK: float = 0.35
## A tune the panel plays for a listen stops by itself after this long.
const AUDITION_S: float = 12.0
## A rooster, a moo and a chime together share this rest.
const ALIVE_GAP_S: float = 20.0
## Track effect sounds (FEATURES F20): by TrackSegment.fx (1 water jets, 2 fog, 3 confetti, 4 light rings) and, for 5, by fx_sound
## (0 horn, 1 whoosh, 2 roar, 3 chimes).
const FX_SOUNDS: PackedStringArray = ["", "fx_jets", "fx_fog", "fx_confetti", "fx_rings"]
const FX_BOX_SOUNDS: PackedStringArray = ["fx_horn", "fx_whoosh", "fx_roar", "fx_chimes"]
## Stalls count after rides in the list of music makers.
const RM_STALL_KEY: int = 1000000
const PIECE_RATIOS: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0, 2.25, 2.5, 3.0, 3.3333]
const PIECE_GAP_S: float = 0.06
const PIECE_RUN_S: float = 0.9
const AMB_NIGHT: int = 7
const AMB_MISTER: int = 8
const AMB_STREAMS: PackedStringArray = ["rain", "wind", "hush", "birds", "crickets", "fountain", "waterfall", "night_air", "mister_hiss"]
## Loudest each ambient sound gets, before the effects volume.
const AMB_CEILING: PackedFloat32Array = [0.5, 0.5, 0.35, 0.3, 0.25, 0.45, 0.55, 0.22, 0.2]

## Ride and flat ride loops play at this share of their planned gain. It keeps the busiest
## mixes from clipping.
const LOOP_TRIM: float = 0.7

## Ambient levels by weather kind (sunny to storm) and by season (winter first).
const WIND_BY_KIND: PackedFloat32Array = [0.0, 0.04, 0.12, 0.2, 0.35, 0.6]
const RAIN_BY_KIND: PackedFloat32Array = [0.0, 0.0, 0.0, 0.3, 0.55, 0.7]
const HUSH_BY_KIND: PackedFloat32Array = [0.0, 0.0, 0.0, 0.55, 0.45, 0.3]
const BIRDS_BY_SEASON: PackedFloat32Array = [0.25, 0.8, 1.0, 0.6]
const CRICKETS_BY_SEASON: PackedFloat32Array = [0.0, 0.6, 1.0, 0.5]

## Cab voice keys. Park voices use ride id * 100 plus a small code.
const KEY_NONE: int = -1
const KEY_CAB_WIND: int = -10
const KEY_CAB_RUMBLE: int = -11
const KEY_CAB_LIFT: int = -12
const KEY_CAB_BRAKE: int = -13
const KEY_CAB_WHINE: int = -14
const KEY_CAB_MOTOR: int = -15
## A rest after each piece of sound making, in ms, so the build thread leaves the frames alone.
const BUILD_PAUSE_MS: int = 3
## The thread of the start sounds rests this many times as long as each piece took, and the thread of the rare
## sounds more, because the game is already on screen when those are made.
const BUILD_REST_CORE: float = 1.0
const BUILD_REST_RARE: float = 3.0
const KEY_CAB_CHUFF: int = -16
const KEY_CAB_CABLE: int = -17
## Quieter rides: their rumble is multiplied by this.
const LOOK_TRIM: Dictionary[String, float] = {"monorail_beam": 0.6, "show_tunnel": 0.8}
## Inside a tunnel the sound loses its top above this many Hz, and gains an echo.
const TUNNEL_CUTOFF: float = 1100.0
const TUNNEL_WET: float = 0.4

## Scenery that makes water noise: fountains (0) and the waterfall (1).
const WATER_DEFS: Dictionary[String, int] = {
	"fountain_small": 0, "fountain_large": 0, "fountain_jets": 0, "fountain_dancing": 0, "jungle_waterfall_rock": 1,
	"lighthouse": 2, "clock_tower": 3, "fair_organ": 4, "windmill_farm": 5, "hay_cart": 5,
}
## Things in the park that make a sound of their own: a lighthouse horn at dusk and in rain, a clock tower
## that strikes on the hour, a fair organ.
const LIGHT_GAP_S: float = 32.0
## The five scenes of the story ride, in the order a car meets them. Each has a sound as the car passes.
const STORY_SOUNDS: PackedStringArray = ["story_dragon", "story_moon", "story_tea", "story_boat", "story_lanterns"]
const StoryScenes: GDScript = preload("res://src/models/trains/story_scenes.gd")
const KEY_SWEEP: int = -20
const KEY_ORGAN: int = -21
const SWEEP_REACH: float = 24.0
## Flat rides with a motor sound. Anything missing uses "cups". "" is silent.
const FLAT_STREAMS: Dictionary[String, String] = {
	"carousel": "organ", "looping_ship": "ship", "swinging_ship": "ship", "great_pendulum": "ship",
	"rowing_boats": "paddles", "swan_boats": "paddles", "bumper_boats": "boat_bump",
	"freefall_tower": "tower_climb", "rocket_tower": "tower_climb", "observation_tower": "belt", "rising_ring": "belt", "big_wheel": "wheel_tune",
	"haunted_house": "haunt_moan", "fun_house": "fun_boing", "cinema_3d": "cinema_reel", "mini_golf": "golf_putt",
	"hedge_maze": "hedge_rustle", "circus_tent": "circus_fanfare", "spiral_slide": "slide_whoosh",
	"bumper_cars": "whine", "flip_gondola": "ship", "motion_simulator": "belt", "spin_drum": "cups", "spinning_cups": "cups",
	"swing_tower": "belt", "twisting_arm": "cups",
}
## The quiet attractions. They have no motor: one short sound now and then while the ride runs, with its gain.
## The circus tent and the haunted house are a little bigger.
const QUIET_SHOTS: Dictionary[String, float] = {
	"haunt_moan": 0.55, "fun_boing": 0.4, "cinema_reel": 0.35, "golf_putt": 0.4,
	"hedge_rustle": 0.35, "circus_fanfare": 0.55, "slide_whoosh": 0.4,
}
## Seconds between two of a quiet ride's sounds. The first comes soon after the ride starts running.
const QUIET_FIRST_MIN: float = 2.0
const QUIET_FIRST_MAX: float = 7.0
const QUIET_GAP_MIN: float = 16.0
const QUIET_GAP_MAX: float = 34.0
## Flat rides that drop: the climb is a loop, the drop one shot. How far through its run the drop falls.
const TOWERS: PackedStringArray = ["freefall_tower", "rocket_tower"]
const TOWER_HOLD_AT: float = 0.5
const TOWER_DROP_AT: float = 0.6
## Flat rides that swing: a swoosh that follows the swing. A swing takes this many seconds.
const SWINGERS: PackedStringArray = ["great_pendulum", "looping_ship", "swinging_ship"]
const SWING_SECONDS: float = 6.0
## Tracked rides with a rumble of their own, though they share a track look with another ride.
const OWN_RUMBLE: Dictionary[String, String] = {"wild_mouse": "rumble_mouse", "spinning_coaster": "rumble_spin"}
## What riders sound like. A strong ride gets screams, from a short yelp to a full train. A gentle one gets laughter.
const SCREAMS: PackedStringArray = ["scream_short", "scream_high", "scream", "scream_group"]
const GIGGLE: String = "giggle"
## The least gap between two shouts from the same train, in seconds.
const SCREAM_HOLD_S: float = 2.5
## Upward acceleration in m/s2 from which a coaster gives a first drop, a hill or a launch its screams.
const AIR_ACCEL: float = -7.0
const AIR_MIN_SPEED: float = 8.0
const AIR_GAP_S: float = 3.0
## Seconds of near silence when a train leaves the top of its lift.
const CREST_HUSH_S: float = 1.1
## How far a passing train ducks the crowd, 0 to 1.
const TRAIN_DUCK: float = 0.6

## The small sounds of the party, building and the night. Made when a park opens, each well under a second.
const PARTY_SOUNDS: PackedStringArray = [
	"soft_no", "piece", "undo_back", "swap_click", "paint_pop", "door_knock", "roof_set", "fanfare_small", "fanfare_big", "night_air", "owl",
]

## Sound sets by track look: [rumble, lift].
const TRACK_SOUNDS: Dictionary = {
	"steel_tube": ["rumble_steel", "chain"],
	"inverted": ["rumble_steel", "chain"],
	"launch": ["rumble_steel", "chain"],
	"hybrid": ["wheels", "chain"],
	"wood": ["rumble_wood", "chain_wood"],
	"mine": ["rumble_mine", "chain_wood"],
	"mouse": ["rumble_mine", "chain_wood"],
	"bobsled": ["rumble_bobsled", "chain_wood"],
	"flume": ["rumble_flume", "belt"],
	"kart_track": ["rumble_kart", "belt"],
	"guide_rail": ["rumble_vintage", "belt"],
	"show_tunnel": ["rumble_story", "belt"],
	"railway": ["rumble_rail", "belt"],
	"monorail_beam": ["rumble_mono", "belt"],
	"cable": ["rumble_cable", "belt"],
	"log_channel": ["rumble_flume", "belt"],
	"rapids_channel": ["rumble_rapids", "belt"],
	"splash_channel": ["rumble_flume", "belt"],
	"bamboo_channel": ["rumble_rapids", "belt"],
	"dragon_spine": ["rumble_steel", "chain"],
	"sidecar_track": ["rumble_kart", "chain"],
	"twin_spike_rail": ["rumble_steel", "chain"],
	"soapbox_road": ["fam_planks", "belt"],
	"toboggan_trough": ["fam_ice_hiss", "belt"],
	"treetop_rail": ["fam_pedals", "belt"],
	"steeple_rails": ["fam_hoofs", "belt"],
	"longboat_rail": ["rumble_mono", "belt"],
	"floorless_spine": ["rumble_steel", "chain"],
	"blade_rail": ["rumble_mono", "chain"],
	"superbike_track": ["rumble_kart", "chain"],
	"pipeline_rings": ["rumble_cable", "chain"],
	"storm_rail": ["rumble_steel", "chain"],
	"skyline_girder": ["rumble_steel", "chain"],
	"iron_timber": ["rumble_wood", "chain_wood"],
	"cloud_spine": ["rumble_steel", "chain"],
	"moonwalk_rail": ["rumble_steel", "chain"],
	"somersault_rail": ["rumble_mono", "chain"],
	"trapdoor_rail": ["rumble_steel", "chain"],
}
## The speed in m/s at which a gentle ride is at its fullest sound. Other looks use 25.
const LOOK_REF: Dictionary[String, float] = {
	"kart_track": 14.0, "guide_rail": 7.0, "show_tunnel": 4.0, "railway": 8.0, "monorail_beam": 14.0,
	"cable": 5.0, "log_channel": 12.0, "rapids_channel": 8.0, "splash_channel": 14.0,
	"bamboo_channel": 9.0, "soapbox_road": 12.0, "treetop_rail": 6.0, "steeple_rails": 12.0, "longboat_rail": 10.0, "toboggan_trough": 14.0,
}
## Track looks that float on water. A boat that lands after a drop splashes.
const WATER_LOOKS: PackedStringArray = ["flume", "log_channel", "rapids_channel", "splash_channel", "bamboo_channel"]
## Seconds between sound effects of the same kind on the same train.
const SPLASH_GAP: float = 4.0
const PHOTO_GAP: float = 3.0
const WHISTLE_GAP: float = 12.0
## The music of a show is played only at about the speed of one game second a second.
const SPEED_WINDOW: float = 0.6
const SPEED_TICK_CAP: int = 6
## How far the music may drift from the show's tick before it is moved, in seconds.
const SHOW_DRIFT_S: float = 0.45
## Seconds a built show track stays in memory after its last use.
const SHOW_KEEP_S: float = 45.0
## The prebuild of tonight's show starts this many ticks before it (150 s).
const SHOW_PREBUILD_TICKS: int = 3000
## Loudest firework sound at no distance, and the distance in metres where it halves.
const FW_LOUD: float = 0.8
const FW_HALF_M: float = 50.0
## What each effect sounds like: [sound, when, gain, pitch]. When: 0 at the launch, 1 at the burst,
## 2 a moment after the burst.
const FW_SOUNDS: Dictionary = {
	"peony": [["fw_whistle", 0, 0.5, 1.0], ["fw_thump", 1, 1.0, 1.0]],
	"ring": [["fw_whistle", 0, 0.5, 1.15], ["fw_thump", 1, 0.8, 1.15]],
	"willow": [["fw_whistle", 0, 0.45, 0.9], ["fw_thump", 1, 0.6, 0.9], ["fw_shimmer", 2, 0.7, 1.0]],
	"crackle": [["fw_whistle", 0, 0.45, 1.1], ["fw_thump", 1, 0.5, 1.2], ["fw_crackle", 2, 0.8, 1.0]],
	"comet": [["fw_comet", 0, 0.8, 1.0], ["fw_thump", 1, 0.35, 1.3]],
	"palm": [["fw_whistle", 0, 0.5, 0.95], ["fw_thump", 1, 1.0, 0.85], ["fw_crackle", 2, 0.5, 0.9]],
	"strobe": [["fw_whistle", 0, 0.4, 1.05], ["fw_thump", 1, 0.5, 1.0], ["fw_ticks", 2, 0.7, 1.0]],
	"fountain": [["fw_fountain", 0, 0.7, 1.0]],
}

## A firework sound waiting for its moment.
class Shot extends RefCounted:
	var live: bool = false
	var wait: float = 0.0
	var stream: String = ""
	var gain: float = 0.0
	var pitch: float = 1.0


class LoopVoice extends RefCounted:
	var player: AudioStreamPlayer
	## True from the moment the director starts the voice until it stops it. Counts even out of the tree, where nothing can sound.
	var active: bool = false
	var key: int = -1
	var stream_name: String = ""
	var gain: float = 0.0
	var target: float = 0.0
	var pitch: float = 1.0

## One wish for a loop this round. Pooled, so planning allocates nothing.
class Want extends RefCounted:
	var key: int = -1
	var stream: String = ""
	var gain: float = 0.0
	var pitch: float = 1.0

## Builds every sound on a worker thread. Tests may swap it.
var bank: SoundBank = SoundBank.new()
## Finished sounds by name. Only the main thread touches this.
var sounds: Dictionary[String, AudioStreamWAV] = {}
## False in tests that fill `sounds` themselves.
var auto_build: bool = true
var paused: bool = false
## Milliseconds the build thread spent, set when the last sound is done.
var build_ms: float = 0.0
## True when every sound is built, tunes included.
var ready_to_play: bool = false
## The last interface sound asked for, for tests and debugging.
var last_ui_sound: String = ""
## The tune playing or last played, for tests and debugging.
var last_tune: String = ""
## The last shout or cheer of riders and crowds, for tests.
var last_burst: String = ""
## How many times a tune was due but none was in memory yet, for reports. It should stay 0.
var late_tunes: int = 0
## Thunder rolls so far and the gain of the last one, for tests.
var thunder_count: int = 0
var burst_count: int = 0
var thunder_gain: float = 0.0
## Sound effects played this session, for tests: the last shot and how many.
var last_shot: String = ""
var shot_count: int = 0
## Firework sounds started and dropped for want of a free voice.
var fw_played: int = 0
var fw_dropped: int = 0
var last_fw: String = ""
## True while the music of a show plays. show_position is where it was last started, in seconds.
var show_playing: bool = false
var show_position: float = 0.0
## How many times the show music was started or moved.
var show_seeks: int = 0
## The show track held in memory ("" for none), and the stream.
var show_track_id: String = ""
var show_stream: AudioStreamWAV
## Milliseconds the last show track took to build.
var show_build_ms: float = 0.0
## How hard the build threads rest. Public so a measuring script can try other values.
var rest_core: float = BUILD_REST_CORE
var rest_rare: float = BUILD_REST_RARE
var _thread: Thread
## Tests set this from 0 to 1 to fake the hour. A negative value means: ask the world.
var night_override: float = -1.0

var _park: Park
var _focus: Vector3 = Vector3.ZERO
var _zoom: float = 40.0
var _levels: Dictionary[String, float] = {}
var _music: AudioStreamPlayer
var _music_gain: float = 1.0
var _ui: Array[AudioStreamPlayer] = []
var _ui_next: int = 0
var _cheers: Array[AudioStreamPlayer] = []
var _cheer_next: int = 0
var _thunder: AudioStreamPlayer
var _crowd2: LoopVoice
var _kids: LoopVoice
var _kids_target: float = 0.0
var _rare: SoundBank = SoundBank.new()
var _rare_thread: Thread
var _tunnel: float = 0.0
var _tunnel_goal: float = 0.0
var _tunnel_ready: bool = false
var _laps_left: Dictionary[int, int] = {}
## Rides whose kart race already has its winner, until the next race starts.
var _race_won: Dictionary[int, bool] = {}
## Park music: how it was last played, the mood it is in, and how long the game has been calm.
const PARK_MUSIC_BUS: String = "Park music"
const CALM_S: float = 30.0
const CALM_STEP_S: float = 25.0
var last_variation: Dictionary = {}
var building_held: bool = false
var _last_var: Dictionary[String, int] = {}
var _busy: float = 0.0
var _mood_gain: float = 1.0
var _mood_cut: float = log(MusicPlan.OPEN_HZ)
var _mood_wet: float = 0.06
var _tune_clock: float = 0.0
var _tune_dur: float = 0.0
var _park_bus_ready: bool = false
var _calm_s: float = 0.0
var _calm_next: float = 0.0
## Rare sounds asked for so far, for tests.
var rare_asked: PackedStringArray = PackedStringArray()
var _show_player: AudioStreamPlayer
var _fw: Array[AudioStreamPlayer] = []
var _fw_ends: PackedFloat64Array = PackedFloat64Array()
var _shots: Array[Shot] = []
var _show_builder: ShowMusic
var _show_build_id: String = ""
var _show_task: int = -1
var _show_gain: float = 0.0
var _show_target: float = 0.0
var _show_from: float = 0.0
var _show_clock: float = 0.0
var _show_idle: float = 0.0
var _show_duck: float = 1.0
var _show_active: bool = false
var _preview_id: String = ""
var _preview_clock: float = 0.0
var _preview_from: float = 0.0
var _speed_game: float = 0.0
var _speed_real: float = 0.0
var _speed_ratio: float = 1.0
var _fast: bool = false
var _speed_known: bool = false
var _loops: Array[LoopVoice] = []
var _amb: Array[LoopVoice] = []
var _crowd: LoopVoice
var _wants: Array[Want] = []
var _want_count: int = 0
var _order: PackedInt32Array = PackedInt32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ride_timer: float = 0.0
var _crowd_timer: float = 0.0
var _ambient_due: bool = false
var _farms: PackedVector3Array = PackedVector3Array()
var _misters: PackedVector3Array = PackedVector3Array()
var _mister_found: PackedVector3Array = PackedVector3Array()
var _mister_at: int = -1
var _items_seen: int = -1
var _prev_night: float = 0.0
var _alive_next: float = 0.0
var _fx_seg: Dictionary[int, int] = {}
var _rm_players: Array[AudioStreamPlayer] = []
var _rm_owner: PackedInt32Array = PackedInt32Array([-1, -1])
var _rm_tune: PackedInt32Array = PackedInt32Array([-1, -1])
var _rm_goal: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _rm_gain: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var _rm_wanted: Dictionary[int, float] = {}
var _used_at: Dictionary[String, float] = {}
var _idle_check: float = 0.0
var _rm_level: float = 0.0
var _audition: int = -1
var _audition_until: float = 0.0
var _audition_player: AudioStreamPlayer
## Things that play a moment later: [due clock, kind (0 interface, 1 shot), sound, gain, pitch]. A row of wall
## pieces and the cheer after a fanfare are made this way.
var _later: Array[Array] = []
var _piece_run: int = 0
var _piece_last: float = -10.0
var _piece_next: float = 0.0
var _opened_once: Dictionary[int, bool] = {}
var _passed_once: Dictionary[int, bool] = {}
var _first_join_done: bool = false
var _fanfare_duck: float = 0.0
var _win_at: float = -100.0
var _lose_at: float = -100.0
var _owl_wait: float = 30.0
var _soft_cool: Dictionary[String, float] = {}
## With real building on, only the tune that plays and the one after it are kept in memory. The others are
## let go and come back from the cache on the device when their turn comes.
var trim_tunes: bool = true
var _next_tune: String = ""
var _crowd_target: float = 0.0
var _music_wait: float = 3.0
var _recent_tunes: PackedStringArray = PackedStringArray()
var _slow_speed: Dictionary[int, float] = {}
var _still: Dictionary[int, bool] = {}
var _was_lift: Dictionary[int, bool] = {}
var _crest_until: Dictionary[int, float] = {}
var _drop_pending: Dictionary[int, bool] = {}
## How near a fast, big train is to the camera, 0 to 1, set by the ride planning and smoothed into _train_duck.
var _train_near: float = 0.0
var _train_duck: float = 0.0
## The stage of each tower ride, to tell when its drop begins.
var _tower_stage: Dictionary[int, int] = {}
var _quiet_next: Dictionary[int, float] = {}
var _photo_in: Dictionary[int, bool] = {}
var _hi: Dictionary[int, float] = {}
var _prev_y: Dictionary[int, float] = {}
var _event_cd: Dictionary[int, float] = {}
var _cheer_cooldown: Dictionary[int, float] = {}
var _event_cooldown: Dictionary[String, float] = {}
var _look_cache: Dictionary[String, String] = {}
var _clock: float = 0.0

# Ride camera.
var _riding: bool = false
var _ride_pos: Vector3 = Vector3.ZERO
var _ride_speed: float = 0.0
var _ride_id: int = 0
var _cab_prev: float = 0.0
var _cab_accel: float = 0.0
var _cab_scream_at: float = 0.0
var _cab_was_lift: bool = false
var _cab_drop_at: float = 0.0
var _cab_air_y: float = 0.0
var _cab_air_vy: float = 0.0
var _cab_air_at: float = 0.0
var _scream_hold: Dictionary[int, float] = {}
var _air_y: Dictionary[int, float] = {}
var _air_vy: Dictionary[int, float] = {}
var _air_at: Dictionary[int, float] = {}
var _cab_hi: float = 0.0
var _cab_prev_y: float = 0.0
var _cab_photo: bool = false
var _cab_photo_at: float = 0.0
var _cab_still: bool = true
var _cab_whistle_at: float = 0.0
var _cab_splash_at: float = 0.0

# Ambience.
var _last_tick: int = -1
var _adv_game: float = 0.0
var _settle: float = 0.0
var _duck: float = 1.0
var _amb_target: PackedFloat32Array = PackedFloat32Array()
var _thunder_wait: float = 30.0
var _fountains: PackedVector3Array = PackedVector3Array()
var _falls: PackedVector3Array = PackedVector3Array()
var _beacons: PackedVector3Array = PackedVector3Array()
var _clocks: PackedVector3Array = PackedVector3Array()
var _organs: PackedVector3Array = PackedVector3Array()
var _last_hour: int = -1
var _light_at: float = 0.0
var _story_at: Dictionary[int, float] = {}
var _story_places: Dictionary[int, Array] = {}
var _story_seg: Dictionary[int, int] = {}
var _water_at: int = -1
var _water_tmp: Array[PackedVector3Array] = []
var _water_count: int = -1
var _water_age: float = 99.0


func _init() -> void:
	_rng.seed = 777
	_ensure_buses()
	for bus_key: String in BUS_NAMES:
		_levels[bus_key] = DEFAULT_LEVELS[bus_key]
		_apply_level(bus_key)
	_music = _make_player(PARK_MUSIC_BUS)
	_music.finished.connect(_on_music_finished)
	for i: int in RM_VOICES:
		_rm_players.append(_make_player("Music"))
	_audition_player = _make_player("Music")
	for i: int in MAX_UI_VOICES:
		_ui.append(_make_player("UI"))
	for i: int in MAX_CHEER_VOICES:
		_cheers.append(_make_player("Rides"))
	_thunder = _make_player("Rides")
	_show_player = _make_player("Music")
	for i: int in MAX_FW_VOICES:
		_fw.append(_make_player("Rides"))
	_fw_ends.resize(MAX_FW_VOICES)
	for i: int in MAX_FW_PENDING:
		_shots.append(Shot.new())
	for i: int in MAX_LOOP_VOICES:
		var v: LoopVoice = LoopVoice.new()
		v.player = _make_player("Rides")
		_loops.append(v)
	for i: int in AMB_STREAMS.size():
		var a: LoopVoice = LoopVoice.new()
		a.player = _make_player("Rides")
		a.stream_name = AMB_STREAMS[i]
		_amb.append(a)
	_amb_target.resize(AMB_STREAMS.size())
	_crowd = LoopVoice.new()
	_crowd.player = _make_player("Crowd")
	_crowd.stream_name = "crowd"
	_crowd2 = LoopVoice.new()
	_crowd2.player = _make_player("Crowd")
	_crowd2.stream_name = "crowd2"
	_kids = LoopVoice.new()
	_kids.player = _make_player("Crowd")
	_kids.stream_name = "kids"
	bank.lazy_rare = true
	for i: int in 48:
		_wants.append(Want.new())
	_order.resize(48)


func _ready() -> void:
	start_build()


## Starts the build thread once. _ready calls it; tests call it by hand when
## the node is not in a running tree.
func start_build() -> void:
	if auto_build and _thread == null:
		_set_up_cache(bank)
		bank.retain = false
		bank.pause_ms = BUILD_PAUSE_MS
		bank.rest_ratio = rest_core
		_thread = Thread.new()
		_thread.start(bank.build_until_done, Thread.PRIORITY_LOW)


func _exit_tree() -> void:
	_stop_build()
	_stop_rare()
	_cancel_show_build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_stop_build()
		_stop_rare()
		_cancel_show_build()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# The app left the screen: nothing may sound, and no sound is made in the background.
		_later.clear()
		if what == NOTIFICATION_APPLICATION_PAUSED:
			AudioServer.set_bus_mute(0, true)
		hold_building(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if what == NOTIFICATION_APPLICATION_RESUMED:
			AudioServer.set_bus_mute(0, false)
		hold_building(false)


## Asks the build thread to stop and waits for it. Safe to call twice.
func _stop_build() -> void:
	if _thread != null:
		bank.cancel()
		_thread.wait_to_finish()
		_thread = null


## Asks for the rare sounds the park needs, now that its rides are known. A made sound comes from the
## cache, so after the first launch this costs only a read.
func _need_for_park() -> void:
	if _park == null:
		return
	_need("kids")
	_need("crowd2")
	for n: String in PARTY_SOUNDS:
		_need(n)
	for id: int in _park.rides.ids:
		var ride: Ride = _park.rides.ride(id)
		if ride == null or ride.def == null:
			continue
		for name: String in ride_sounds(ride):
			if not name.begins_with("fam_"):
				_need(name)


## Holds or lets go of the sound making threads. The app calls this when it leaves or returns to the screen.
func hold_building(held: bool) -> void:
	bank.set_paused(held)
	_rare.set_paused(held)
	building_held = held


func _stop_rare() -> void:
	if _rare_thread != null:
		_rare.cancel()
		_rare_thread.wait_to_finish()
		_rare_thread = null


## Sounds are kept on the device, so only the first launch has to make them.
func _set_up_cache(target: SoundBank) -> void:
	target.cache_dir = SoundCache.default_dir()


## Asks for a rare sound (a ride's, a firework's, children's laughter). It is made on a worker thread and
## turns up in `sounds` a moment later. Nothing is made for rides the park does not have.
func _need(name: String) -> void:
	if sounds.has(name) or rare_asked.has(name) or not (SoundBank.is_rare(name) or Tunes.MUSIC_IDS.has(name)):
		return
	rare_asked.append(name)
	_used_at[name] = _clock
	if not auto_build:
		return
	_rare.queue_name(name)
	_ensure_rare_thread()


## Starts the worker for rare sounds when something waits and no worker is running. A worker that has just
## looked at an empty queue and is about to end does not see a sound queued a moment later, so this is also
## called every frame from _take_rare: the sound is never left waiting.
func _ensure_rare_thread() -> void:
	if not auto_build:
		return
	if _rare_thread != null and not _rare_thread.is_alive():
		_rare_thread.wait_to_finish()
		_rare_thread = null
	if _rare_thread == null and _rare.has_queued():
		_set_up_cache(_rare)
		_rare.retain = false
		_rare.pause_ms = BUILD_PAUSE_MS
		_rare.rest_ratio = rest_rare
		_rare_thread = Thread.new()
		_rare_thread.start(_rare.build_queued, Thread.PRIORITY_LOW)


func _take_rare() -> void:
	if _rare.has_queued():
		_ensure_rare_thread()
	if _rare_thread == null and not _rare.has_queued():
		return
	var got: Dictionary[String, AudioStreamWAV] = _rare.take_finished()
	for key: String in got:
		sounds[key] = got[key]


## Takes sounds the build thread has finished. The thread never touches
## anything here.
func _process(delta: float) -> void:
	if _thread != null and not ready_to_play:
		var got: Dictionary[String, AudioStreamWAV] = bank.take_finished()
		var core: int = 0
		for key: String in got:
			sounds[key] = got[key]
		for key: String in sounds:
			if not SoundBank.is_rare(key):
				core += 1
		if core >= bank.expected_count():
			_stop_build()
			build_ms = bank.generation_ms
			ready_to_play = true
			print_verbose("audio built in %.0f ms" % build_ms)
	_clock += delta
	_take_rare()
	_run_show(delta)
	_run_tunnel(delta)
	_run_later()
	_fade_ride_music(delta)
	_run_shots(delta)
	_run_music(delta)
	_fade_voices(delta)
	_fade_ambient(delta)


func show_park(park: Park) -> void:
	_park = park
	_slow_speed.clear()
	_quiet_next.clear()
	_later.clear()
	_first_join_done = false
	_opened_once.clear()
	_passed_once.clear()
	_cheer_cooldown.clear()
	_scream_hold.clear()
	_air_y.clear()
	_air_vy.clear()
	_air_at.clear()
	_event_cooldown.clear()
	for v: LoopVoice in _loops:
		v.target = 0.0
	_crowd_target = 0.0
	_riding = false
	_last_tick = -1
	_adv_game = 0.0
	_settle = SETTLE_S
	_thunder_wait = _rng.randf_range(15.0, 40.0)
	_fountains.clear()
	_falls.clear()
	_beacons.clear()
	_clocks.clear()
	_organs.clear()
	_water_count = -1
	_water_age = 99.0
	_amb_target.fill(0.0)
	_still.clear()
	_photo_in.clear()
	_hi.clear()
	_prev_y.clear()
	_event_cd.clear()
	_laps_left.clear()
	_race_won.clear()
	_tunnel_goal = 0.0
	_speed_game = 0.0
	_speed_real = 0.0
	_speed_ratio = 1.0
	_fast = false
	_speed_known = false
	_need_for_park()
	_preview_id = ""
	_show_active = false
	for sh: Shot in _shots:
		sh.live = false
	_stop_show_now()


## Called every frame by the park screen. events are this frame's simulation
## events, camera_focus the park camera's focus, zoom its dp per tile.
func update_audio(events: Array[Dictionary], camera_focus: Vector3, zoom: float, delta: float) -> void:
	_focus = _ride_pos if _riding else camera_focus
	_zoom = RIDE_ZOOM if _riding else (zoom if zoom > 0.0 else 40.0)
	var stepped: int = 0
	if _park != null:
		var tick: int = _park.clock.tick
		if _last_tick >= 0:
			stepped = maxi(tick - _last_tick, 0)
			_adv_game += float(stepped) / TICKS_PER_S
		_last_tick = tick
	_track_speed(stepped, delta)
	for e: Dictionary in events:
		_on_event(String(e.get("kind", "")), e.get("data", {}))
	_ride_timer += delta
	_crowd_timer += delta
	var planned_rides: bool = false
	if _ride_timer >= RIDE_INTERVAL:
		_plan_rides(_ride_timer)
		_ride_timer = 0.0
		planned_rides = true
	# The crowd and the ambient plans never share a frame with the ride plan, so no frame carries all three.
	# A long frame (a test, a pause) does them together.
	var spread: bool = delta < RIDE_INTERVAL
	if _ambient_due:
		_ambient_due = false
		_plan_ambient()
		_plan_ride_music()
	elif _crowd_timer >= CROWD_INTERVAL and not (planned_rides and spread):
		_plan_crowd()
		_crowd_timer = 0.0
		if spread:
			_ambient_due = true
		else:
			_plan_ambient()
			_plan_ride_music()


## Tells the director where the ride camera is. Call it every frame, before
## update_audio: riding is true while the ride camera is on, eye its position,
## speed_mps the train speed and ride_id the ride being ridden. With riding
## false the listener goes back to the park camera's focus.
func set_ride_view(riding: bool, eye: Vector3, speed_mps: float, ride_id: int) -> void:
	if riding and not _riding:
		_cab_prev = speed_mps
		_cab_accel = 0.0
		_cab_air_y = eye.y
		_cab_air_vy = 0.0
		_cab_was_lift = false
		_cab_drop_at = 0.0
	_riding = riding
	_ride_pos = eye
	_ride_speed = maxf(speed_mps, 0.0)
	_ride_id = ride_id


## Where the listener is now.
func listener_position() -> Vector3:
	return _focus


## Plays a built show track from a position, over the park, until preview_stop. For the show
## editor's preview. Real time, whatever the park's speed. If the track is still being built,
## the music starts at the right place when it is ready.
func preview_play(track: String, position_s: float = 0.0) -> void:
	if not ShowMusic.has_track(track):
		return
	_preview_id = track
	_preview_from = maxf(position_s, 0.0)
	_preview_clock = _clock
	_stop_show_now()
	_ensure_show(track)


## Stops the preview. The built track stays in memory for a while, so playing again is quick.
func preview_stop() -> void:
	_preview_id = ""


## One firework of the preview, as the editor makes it: the launch dictionary of a cue.
func preview_burst(launch: Dictionary) -> void:
	_fw_cue(launch, false)


## The editor's sound_hook signal goes here: kind "play" {track, position_s}, "stop", "burst".
func on_show_hook(kind: String, data: Dictionary) -> void:
	match kind:
		"play":
			preview_play(String(data.get("track", "")), float(data.get("position_s", 0.0)))
		"stop":
			preview_stop()
		"burst":
			preview_burst(data)


## True while a show is running or previewed: the park music is away.
func show_active() -> bool:
	return _show_active


## Where the show music should be now, in seconds, or -1 when no show wants music.
func show_wanted_position() -> float:
	var info: Dictionary = _show_info()
	return float(info["pos"]) if bool(info["live"]) else -1.0


## Gives a built show track (tests, or a shell that built it itself).
func provide_show_music(id: String, stream: AudioStreamWAV) -> void:
	show_track_id = id
	show_stream = stream


## Tells the director the game's speed as a number (0 paused, 1, 2 or 4). Optional: the director also works it
## out from how fast the park's ticks come.
func set_game_speed(multiplier: float) -> void:
	_speed_ratio = maxf(multiplier, 0.0)
	_speed_game = 0.0
	_speed_real = 0.0
	_fast = _speed_ratio > 1.7
	_speed_known = true


func is_riding() -> bool:
	return _riding


## Interface and event sounds, such as "tap", "build", "refuse", "demolish",
## "cash", "win", "connect", "award".
func play_ui(sound: String) -> void:
	# The win card asks for "win" three seconds after the fanfare already played, and a lost park asks for a
	# refusal after its two notes. One sound is enough for each moment.
	if sound == "win" and _clock - _win_at < WIN_QUIET_S:
		return
	if sound == "refuse" and _clock - _lose_at < WIN_QUIET_S:
		return
	if sound == "connect" and not _first_join_done:
		_first_join_done = true
		_fanfare(false)
		last_ui_sound = "fanfare_small"
		return
	_play_ui_at(sound, 1.0, 1.0)


## Plays an interface sound at a pitch (1 is as made) and a gain from 0 to 1.
func play_ui_pitched(sound: String, pitch: float, gain: float) -> void:
	_play_ui_at(sound, pitch, gain)


func _play_ui_at(sound: String, pitch: float, gain: float) -> void:
	last_ui_sound = sound
	var stream: AudioStreamWAV = sounds.get(sound)
	if stream == null:
		_need(sound)
		return
	if not is_inside_tree():
		return
	var p: AudioStreamPlayer = _ui[_ui_next]
	_ui_next = (_ui_next + 1) % _ui.size()
	p.stream = stream
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(clampf(gain, 0.01, 1.0))
	p.play()


## The tool host's notice, said in sound: undo steps back, anything else that went well is the build tone, a
## refusal is a soft low pair. The park screen calls this where it used to call play_ui("build" or "refuse").
func notice(text: String, good: bool) -> void:
	if text.begins_with("Undone"):
		play_ui("undo_back")
	elif good:
		play_ui("build")
	else:
		_play_ui_at("soft_no", 1.0, 0.55)


## A celebration. The big one is the win: a fanfare, the crowd cheering twice, the music stepping back for a few
## seconds. The small one is a first (a first ride open, a first pass of a test, a first queue joined).
func _fanfare(big: bool) -> void:
	if big:
		_win_at = _clock
		_fanfare_duck = 1.0
		play_ui("fanfare_big")
		_later.append([_clock + 0.9, 1, "cheer", 0.55, 1.0])
		_later.append([_clock + 1.9, 1, "cheer", 0.4, 1.12])
	else:
		_fanfare_duck = maxf(_fanfare_duck, 0.6)
		play_ui("fanfare_small")


## Plays what was put off, when its time has come.
func _run_later() -> void:
	var i: int = 0
	while i < _later.size():
		var item: Array = _later[i]
		if _clock < float(item[0]):
			i += 1
			continue
		_later.remove_at(i)
		if int(item[1]) == 0:
			_play_ui_at(String(item[2]), float(item[4]), float(item[3]))
		else:
			_play_shot(String(item[2]), float(item[3]), float(item[4]))


## One piece of a row of walls, at the next step up the scale. Pieces come as fast as the row is built.
func _queue_piece() -> void:
	if _later.size() >= 24:
		return
	if _clock - _piece_last > PIECE_RUN_S:
		_piece_run = 0
		_piece_next = _clock
	var at: float = maxf(_piece_next, _clock)
	_piece_next = at + PIECE_GAP_S
	_piece_last = at
	var step: int = mini(_piece_run, PIECE_RATIOS.size() - 1)
	_piece_run += 1
	_later.append([at, 0, "piece", 0.8, PIECE_RATIOS[step]])


## A sound with a rest after it, so a drag of many does not nag.
func _soft_once(sound: String, gap: float, gain: float, pitch: float = 1.0) -> void:
	if _clock < float(_soft_cool.get(sound, 0.0)):
		return
	_soft_cool[sound] = _clock + gap
	_play_ui_at(sound, pitch * _rng.randf_range(0.96, 1.05), gain)


## What was built, in sound. Walls come as a rising row, a roof and a door have their own, trees and bushes
## a leafy pop, the rest a single tap.
func _on_built(def_id: String) -> void:
	if _settle > 0.0 or paused:
		return
	if def_id.contains("door") or def_id.contains("gate"):
		_soft_once("door_knock", 0.15, 0.8)
	elif def_id.contains("roof"):
		_soft_once("roof_set", 0.15, 0.7)
	elif def_id.contains("tree") or def_id.contains("bush") or def_id.contains("poplar"):
		_soft_once("paint_pop", 0.07, 0.8)
	else:
		_queue_piece()


## bus: "music", "rides", "crowd" or "ui". level 0 to 1.
func set_volume(bus: String, level: float) -> void:
	if not BUS_NAMES.has(bus):
		return
	_levels[bus] = clampf(level, 0.0, 1.0)
	_apply_level(bus)


func get_volume(bus: String) -> float:
	return _levels.get(bus, 0.0)


## The shell calls this when the game is paused. Rides and crowd go quiet,
## weather and water fade down and hold, interface sounds and music carry on.
func set_paused(is_paused: bool) -> void:
	if is_paused != paused:
		_speed_game = 0.0
		_speed_real = 0.0
		_speed_known = false
	paused = is_paused
	if paused:
		_plan_rides(0.0)
		_crowd_target = 0.0


## Number of loop and one-shot voices playing now.
func active_voices() -> int:
	var n: int = 0
	for v: LoopVoice in _loops:
		if v.active:
			n += 1
	for v: LoopVoice in _amb:
		if v.active:
			n += 1
	if _crowd.active:
		n += 1
	for p: AudioStreamPlayer in _ui:
		if p.playing:
			n += 1
	for p: AudioStreamPlayer in _cheers:
		if p.playing:
			n += 1
	if _crowd2.active:
		n += 1
	if _kids.active:
		n += 1
	if _thunder.playing:
		n += 1
	if _music.playing:
		n += 1
	if show_playing:
		n += 1
	for i: int in _fw_ends.size():
		if _fw_ends[i] > _clock:
			n += 1
	return n


## 0 for day, 1 for night, as the lighting shows it.
func _night_now() -> float:
	return night_override if night_override >= 0.0 else ModelStyle.night()

## The most voices that can play at once.
static func voice_cap() -> int:
	return MAX_LOOP_VOICES + AMB_STREAMS.size() + 1 + MAX_UI_VOICES + MAX_CHEER_VOICES + 1 + 1 + 1 + MAX_FW_VOICES + 2 + RM_VOICES + 1


## Track sounds for a look: [rumble stream, lift stream].
static func sounds_for_look(look: String) -> PackedStringArray:
	return PackedStringArray(TRACK_SOUNDS.get(look, TRACK_SOUNDS["steel_tube"]))


## The rumble and lift sound of a ride: its look's, unless the ride has a rumble of its own.
func _sounds_of(ride: Ride) -> PackedStringArray:
	var snd: PackedStringArray = sounds_for_look(_look_of(ride))
	if OWN_RUMBLE.has(ride.def.id):
		snd[0] = OWN_RUMBLE[ride.def.id]
	return snd


func _ensure_buses() -> void:
	for bus_key: String in BUS_NAMES:
		var bus_name: String = BUS_NAMES[bus_key]
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	# Park music has a bus of its own, so a show's music is never dulled by the park music's mood.
	if AudioServer.get_bus_index(PARK_MUSIC_BUS) < 0:
		AudioServer.add_bus()
		var pm: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(pm, PARK_MUSIC_BUS)
		AudioServer.set_bus_send(pm, "Music")
	# A limiter on the master bus is the last guard against clipping.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)


func _apply_level(bus_key: String) -> void:
	var idx: int = AudioServer.get_bus_index(BUS_NAMES[bus_key])
	if idx < 0:
		return
	var level: float = _levels[bus_key]
	AudioServer.set_bus_mute(idx, level <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(level, 0.001)))


func _make_player(bus_name: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = bus_name
	add_child(p)
	return p


# Events ----------------------------------------------------------------------

## Simulation event to sound. "money.spent" is left out on purpose: one sound
## per purchase would nag.
func _on_event(kind: String, data: Variant) -> void:
	match kind:
		"scenario.won":
			_fanfare(true)
		"scenario.lost":
			_lose_at = _clock
			play_ui("lose")
		"scenario.milestone":
			play_ui("goal")
		"ride.opened":
			var opened: int = int((data as Dictionary).get("ride", 0)) if data is Dictionary else 0
			if opened != 0 and not _opened_once.has(opened):
				_opened_once[opened] = true
				_fanfare(false)
			else:
				play_ui("opened")
		"park.opened":
			play_ui("opened")
		"world.item_built", "world.scenery_built":
			_on_built(String((data as Dictionary).get("def", "")) if data is Dictionary else "")
		"world.paths_built":
			if _settle <= 0.0:
				_soft_once("swap_click", 0.1, 0.8)
		"land.painted":
			if _settle <= 0.0:
				_soft_once("paint_pop", 0.12, 0.7, 0.8)
		"ride.repaired", "world.item_repaired":
			if _clock >= float(_event_cooldown.get("repaired", 0.0)):
				_event_cooldown["repaired"] = _clock + 2.5
				play_ui("repaired")
		"staff.hired":
			play_ui("hired")
		"vip.arrived":
			play_ui("vip")
		"ride.test_failed", "ride.cut_off":
			play_ui("refuse")
		"finance.cash_negative":
			if _clock >= float(_event_cooldown.get(kind, 0.0)):
				_event_cooldown[kind] = _clock + 30.0
				play_ui("refuse")
		"park.loan_taken", "park.loan_repaid":
			play_ui("cash")
		"ride.broke":
			play_ui("clunk")
		"ride.test_passed":
			var passed: int = int((data as Dictionary).get("ride", 0)) if data is Dictionary else 0
			if passed != 0 and not _passed_once.has(passed):
				_passed_once[passed] = true
				_fanfare(false)
			else:
				play_ui("rise")
		"park.award":
			var warning: bool = data is Dictionary and String((data as Dictionary).get("kind", "")) == "warning"
			play_ui("refuse" if warning else "award")
		"ride.crashed":
			_on_crash(data)
		"fireworks.cue":
			if data is Dictionary:
				_fw_cue(data as Dictionary)
		"park.research_done", "park.research_complete":
			play_ui("research")
		"staff.trained":
			play_ui("trained")
		"world.item_broken":
			# Many guests can break things in one minute. At most one crack in two seconds.
			if _clock >= float(_event_cooldown.get(kind, 0.0)):
				_event_cooldown[kind] = _clock + 2.0
				play_ui("broken")


# Music: a tune, a long pause, another tune. Tunes fit the time of day and the
# season, and the last few never come back at once.
func _run_music(delta: float) -> void:
	var goal: float = 0.45 if _riding else 1.0
	_music_gain = move_toward(_music_gain, goal, delta * 0.5)
	_show_duck = move_toward(_show_duck, 0.0 if _show_active else 1.0, delta / 1.5)
	_calm_tick(delta)
	# The mood follows the camera, the hour and the crowd, slowly.
	var mood: Dictionary = MusicPlan.mood(_night_now(), _zoom, _busy)
	_mood_gain = move_toward(_mood_gain, float(mood["gain"]), delta * 0.25)
	_mood_cut = move_toward(_mood_cut, log(float(mood["cutoff"])), delta * 0.5)
	_mood_wet = move_toward(_mood_wet, float(mood["wet"]), delta * 0.1)
	var fade: float = 1.0
	if _tune_dur > 0.0:
		_tune_clock += delta
		fade = MusicPlan.fade(_tune_clock, _tune_dur)
		if _tune_clock >= _tune_dur:
			_tune_dur = 0.0
	_fanfare_duck = move_toward(_fanfare_duck, 0.0, delta / FANFARE_DUCK_S)
	_music.volume_db = linear_to_db(maxf(_music_gain * _show_duck * _mood_gain * fade * (1.0 - 0.4 * _train_duck) * (1.0 - 0.5 * _fanfare_duck) * (1.0 - RM_DUCK * _rm_level), 0.001))
	_apply_mood()
	if _show_active:
		# A show owns the night. The park music steps away and comes back after.
		_music_wait = maxf(_music_wait, 6.0)
		if _show_duck <= 0.01 and _music.playing:
			_music.stop()
		return
	if _music.playing or sounds.is_empty():
		return
	_music_wait -= delta
	if _music_wait > 0.0:
		return
	var season: int = 2
	if _park != null:
		season = Weather.season_of(_park.clock.month())
	var context: PackedStringArray = Tunes.tunes_for(_night_now(), season)
	var pool: PackedStringArray = PackedStringArray()
	for id: String in context:
		if sounds.has(id):
			pool.append(id)
	# Keep two tunes ready for this hour and season. Only the ones needed are made. With tunes let go after
	# they play, the next one is asked for when a tune starts (see _prefetch), so this is only for a tune
	# that is missing (the hour changed).
	if pool.size() < 2 and not _trimming():
		for id: String in context:
			if not sounds.has(id):
				_need(id)
				break
	var id: String = MusicPlan.next_tune(pool, context.size(), _recent_tunes, _rng)
	if _trimming() and _next_tune != "" and pool.has(_next_tune):
		id = _next_tune
	if id == "":
		if last_tune != "":
			late_tunes += 1
		if _trimming() and last_tune != "":
			for missing: String in context:
				if not sounds.has(missing):
					_need(missing)
					break
		_music_wait = 2.0
		return
	_recent_tunes.append(id)
	if _recent_tunes.size() > 4:
		_recent_tunes.remove_at(0)
	last_tune = id
	var how: Dictionary = MusicPlan.variation(id, _last_var.get(id, -1), _rng)
	_last_var[id] = int(how["key"])
	last_variation = how
	var stream: AudioStreamWAV = sounds[id]
	_tune_clock = 0.0
	_tune_dur = maxf(stream.get_length() - float(how["start"]), 1.0) / float(how["pitch"])
	if is_inside_tree():
		_music.stream = stream
		_music.pitch_scale = float(how["pitch"])
		_music.volume_db = -80.0
		_music.play(float(how["start"]))
	_music_wait = _rng.randf_range(MUSIC_GAP_MIN, MUSIC_GAP_MAX)
	if _trimming():
		_prefetch(id, context)


## True when tunes are let go after they have played.
func _trimming() -> bool:
	return auto_build and trim_tunes


## Picks the tune after this one, asks for it, and lets go of every other tune.
func _prefetch(playing: String, context: PackedStringArray) -> void:
	var others: PackedStringArray = PackedStringArray()
	for t: String in context:
		if t != playing:
			others.append(t)
	_next_tune = "" if others.is_empty() else Tunes.choose(others, _recent_tunes, _rng)
	for t: String in Tunes.MUSIC_IDS:
		if t == playing or t == _next_tune:
			continue
		sounds.erase(t)
		var asked_at: int = rare_asked.find(t)
		if asked_at >= 0:
			rare_asked.remove_at(asked_at)
		bank.forget(t)
		_rare.forget(t)
	if _next_tune != "":
		_need(_next_tune)


## Once the game has been calm for a while, the tunes not made yet are made one at a time, a long way apart.
func _calm_tick(delta: float) -> void:
	if not ready_to_play or _show_active or _riding or building_held:
		_calm_s = 0.0
		return
	if _rare.has_queued() or (_rare_thread != null and _rare_thread.is_alive()):
		_calm_s = 0.0
		return
	_calm_s += delta
	_calm_next -= delta
	if _calm_s < CALM_S or _calm_next > 0.0:
		return
	if _trimming():
		if _next_tune != "" and not sounds.has(_next_tune):
			_need(_next_tune)
		return
	for id: String in Tunes.MUSIC_IDS:
		if not sounds.has(id) and not rare_asked.has(id):
			_need(id)
			_calm_next = CALM_STEP_S
			return


## Puts the mood on the park music bus. The filter and the echo are added when the first tune starts.
func _apply_mood() -> void:
	if not _music.playing:
		return
	var idx: int = AudioServer.get_bus_index(PARK_MUSIC_BUS)
	if idx < 0:
		return
	if not _park_bus_ready:
		_park_bus_ready = true
		AudioServer.add_bus_effect(idx, AudioEffectLowPassFilter.new())
		var verb: AudioEffectReverb = AudioEffectReverb.new()
		verb.room_size = 0.55
		verb.damping = 0.5
		verb.dry = 1.0
		AudioServer.add_bus_effect(idx, verb)
	var count: int = AudioServer.get_bus_effect_count(idx)
	if count < 2:
		return
	var low: AudioEffectLowPassFilter = AudioServer.get_bus_effect(idx, count - 2) as AudioEffectLowPassFilter
	var echo: AudioEffectReverb = AudioServer.get_bus_effect(idx, count - 1) as AudioEffectReverb
	if low != null:
		low.cutoff_hz = exp(_mood_cut)
	if echo != null:
		echo.wet = _mood_wet


func _on_music_finished() -> void:
	_music_wait = _rng.randf_range(MUSIC_GAP_MIN, MUSIC_GAP_MAX)


# Show music and firework sounds ---------------------------------------------------

## True when a boat that fell `drop` metres has levelled out (its climb rate vy is no longer a steep
## fall), as it does in the pool at the foot.
static func splash_hit(drop: float, vy: float, speed: float) -> bool:
	return drop >= 3.0 and vy > -1.0 and speed >= 3.0


## True when the train is on or just past a splash pool piece.
func _pool_here(track: TrackRide, train: int) -> bool:
	if train < 0 or train >= track.trains.size() or track.segments.is_empty():
		return false
	var i: int = track.segment_at(track.trains[train].front)
	for k: int in range(maxi(i - 1, 0), mini(i + 1, track.segments.size())):
		if track.segments[k].piece.contains("splash_pool"):
			return true
	return false


## How much of the rider's piece of track is under ground, 0 to 1. Costs nothing in a park with no
## underground building.
func _tunnel_depth(track: TrackRide) -> float:
	if _park == null or not _park.world.underground or track.segments.is_empty():
		return 0.0
	var mine: int = _nearest_train(track)
	if mine < 0:
		return 0.0
	var seg: TrackSegment = track.segments[clampi(track.segment_at(track.trains[mine].front), 0, track.segments.size() - 1)]
	if seg.boxes.is_empty():
		return 0.0
	var below: int = 0
	for box: Array in seg.boxes:
		if Underground.box_state(_park.world, box) != Underground.SURFACE:
			below += 1
	return float(below) / float(seg.boxes.size())


## Inside a tunnel the ride sounds turn dull and echo, and open up again at the end. The filter and the
## echo are put on the ride bus the first time a tunnel is ridden, and switched off outside.
func _run_tunnel(delta: float) -> void:
	if not _riding:
		_tunnel_goal = 0.0
	_tunnel = move_toward(_tunnel, _tunnel_goal, delta * 2.5)
	if not _tunnel_ready and _tunnel <= 0.0:
		return
	var idx: int = AudioServer.get_bus_index("Rides")
	if idx < 0:
		return
	if not _tunnel_ready:
		_tunnel_ready = true
		var low: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
		var verb: AudioEffectReverb = AudioEffectReverb.new()
		verb.room_size = 0.8
		verb.damping = 0.6
		verb.dry = 1.0
		AudioServer.add_bus_effect(idx, low)
		AudioServer.add_bus_effect(idx, verb)
	var count: int = AudioServer.get_bus_effect_count(idx)
	var on: bool = _tunnel > 0.001
	if count >= 2:
		var low_fx: AudioEffectLowPassFilter = AudioServer.get_bus_effect(idx, count - 2) as AudioEffectLowPassFilter
		var verb_fx: AudioEffectReverb = AudioServer.get_bus_effect(idx, count - 1) as AudioEffectReverb
		if low_fx != null:
			low_fx.cutoff_hz = lerpf(16000.0, TUNNEL_CUTOFF, _tunnel)
		if verb_fx != null:
			verb_fx.wet = TUNNEL_WET * _tunnel
		AudioServer.set_bus_effect_enabled(idx, count - 2, on)
		AudioServer.set_bus_effect_enabled(idx, count - 1, on)


## 0 outside, 1 deep in a tunnel, as the director hears it now.
func tunnel_level() -> float:
	return _tunnel


## True when the train's front is over a photo piece.
func _photo_at(track: TrackRide, train: int) -> bool:
	if train < 0 or train >= track.trains.size() or track.segments.is_empty():
		return false
	var i: int = track.segment_at(track.trains[train].front)
	if i < 0 or i >= track.segments.size():
		return false
	return track.segments[i].flags & TrackSegment.FLAG_PHOTO != 0


## True and starts the wait when this kind of sound is allowed again.
func _cool(key: int, gap: float) -> bool:
	if _clock < float(_event_cd.get(key, 0.0)):
		return false
	_event_cd[key] = _clock + gap
	return true


## Works out the game's speed from the ticks that come in each window of real time.
func _track_speed(ticks: int, delta: float) -> void:
	if paused or _park == null:
		_speed_game = 0.0
		_speed_real = 0.0
		return
	# One frame that carries a jump (a load, a long hitch) must not look like a fast game.
	_speed_game += float(mini(ticks, SPEED_TICK_CAP)) / TICKS_PER_S
	_speed_real += delta
	if _speed_real >= SPEED_WINDOW:
		_speed_ratio = _speed_game / _speed_real
		_speed_game = 0.0
		_speed_real = 0.0
		_fast = _speed_ratio > (1.3 if _fast else 1.7)
		_speed_known = true


## What the show wants of the music now: its track, the position in seconds, whether it
## should sound, whether a show owns the night, and tonight's track to build ahead.
func _show_info() -> Dictionary:
	var info: Dictionary = {"id": "", "pos": 0.0, "live": false, "active": false, "prebuild": ""}
	if _preview_id != "":
		var ppos: float = _preview_from + (_clock - _preview_clock)
		info["id"] = _preview_id
		info["pos"] = ppos
		info["active"] = true
		info["live"] = ppos < float(ShowMusic.length_s(_preview_id))
		return info
	if _park == null:
		return info
	var fw: Fireworks = _park.day_night.fireworks
	var st: Dictionary = fw.state_at(_park.clock.tick)
	if bool(st.get("running", false)):
		var id: String = String(st.get("track", ""))
		if ShowMusic.has_track(id):
			var pos: float = float(st.get("music_s", 0.0))
			info["id"] = id
			info["pos"] = pos
			info["active"] = true
			info["live"] = not paused and _speed_known and not _fast and pos < float(ShowMusic.length_s(id))
		return info
	var tick: int = _park.clock.tick
	var at: int = DayNight.position_at(tick)
	if at >= Fireworks.START_POSITION - SHOW_PREBUILD_TICKS and at < Fireworks.START_POSITION:
		var slot: int = fw.due_slot(_park, DayNight.cycle_at(tick))
		var s: Fireworks.Show = fw.show_at(slot)
		if s != null and ShowMusic.has_track(s.track):
			info["prebuild"] = s.track
	return info


func _run_show(delta: float) -> void:
	var info: Dictionary = _show_info()
	var id: String = String(info["id"])
	_show_active = bool(info["active"])
	var want: String = id if id != "" else String(info["prebuild"])
	if want != "":
		_ensure_show(want)
		for fx: String in ["fw_whistle", "fw_thump", "fw_thump_far", "fw_crackle", "fw_comet", "fw_fountain", "fw_shimmer", "fw_ticks"]:
			_need(fx)
	_poll_show()
	var pos: float = float(info["pos"])
	var ready: bool = show_stream != null and show_track_id == id
	if bool(info["live"]) and ready:
		_show_idle = 0.0
		_show_target = 1.0
		if not show_playing or absf(_show_estimate() - pos) > SHOW_DRIFT_S:
			_show_start(pos)
	else:
		_show_target = 0.0
		if want != "" or show_playing or _show_builder != null:
			_show_idle = 0.0
		else:
			_show_idle += delta
			if _show_idle > SHOW_KEEP_S:
				_release_show()
	_show_gain = move_toward(_show_gain, _show_target, delta * 3.0)
	if show_playing:
		if is_inside_tree():
			_show_player.volume_db = linear_to_db(maxf(_show_gain, 0.0001))
		var over: bool = show_stream != null and _show_estimate() >= float(ShowMusic.length_s(show_track_id))
		if over or (_show_target <= 0.0 and _show_gain <= 0.001):
			_stop_show_now()


## Where the show music is now, in seconds, by the real clock since it was started.
func _show_estimate() -> float:
	return _show_from + (_clock - _show_clock)


func _show_start(pos: float) -> void:
	if not show_playing:
		_show_gain = 0.0
	show_playing = true
	show_position = pos
	show_seeks += 1
	_show_from = pos
	_show_clock = _clock
	if is_inside_tree():
		_show_player.stream = show_stream
		_show_player.play(pos)


func _stop_show_now() -> void:
	show_playing = false
	_show_gain = 0.0
	if _show_player != null and _show_player.playing:
		_show_player.stop()


## Starts building a track on the worker thread unless it is built or being built.
func _ensure_show(id: String) -> void:
	if show_stream != null and show_track_id == id:
		return
	if _show_builder != null:
		if _show_build_id == id:
			return
		_cancel_show_build()
	if show_stream != null:
		_stop_show_now()
		_release_show()
	if not auto_build or not ShowMusic.has_track(id):
		return
	_show_builder = ShowMusic.new(id)
	_show_builder.cache_dir = SoundCache.default_dir()
	_show_build_id = id
	_show_task = WorkerThreadPool.add_task(_show_builder.build_until_done, false, "show music")


func _poll_show() -> void:
	if _show_builder == null or not _show_builder.is_finished():
		return
	WorkerThreadPool.wait_for_task_completion(_show_task)
	_show_task = -1
	show_stream = _show_builder.result()
	show_track_id = _show_build_id
	show_build_ms = _show_builder.build_ms
	_show_builder = null
	_show_build_id = ""


func _cancel_show_build() -> void:
	if _show_builder != null:
		_show_builder.cancel()
	if _show_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_show_task)
		_show_task = -1
	_show_builder = null
	_show_build_id = ""


func _release_show() -> void:
	show_stream = null
	show_track_id = ""


## One firework cue (the simulation's "fireworks.cue", or the editor's launch). Each effect
## has its own sounds. They are softer and later the farther away the burst is. Real time is
## used for the preview, and the simulation's speed for the park.
func _fw_cue(data: Dictionary, scaled: bool = true) -> void:
	var effect: String = String(data.get("effect", ""))
	if not FW_SOUNDS.has(effect):
		return
	var at: Vector3 = data["pos"] if data.get("pos") is Vector3 else _focus
	var h: float = float(data.get("height_m", 30.0))
	var size: float = float(data.get("size", 12.0))
	var flat: float = Vector2(at.x - _focus.x, at.z - _focus.z).length()
	var d: float = sqrt(flat * flat + h * h * 0.25)
	var g: float = FW_LOUD / (1.0 + (d / FW_HALF_M) * (d / FW_HALF_M))
	if g < 0.03:
		return
	var fast: bool = _fast and scaled
	var scale: float = 1.0 / clampf(_speed_ratio, 1.0, 4.0) if scaled else 1.0
	var rise: float = h / 10.0 * 0.32 + 0.4 if h > 0.5 else 0.0
	var travel: float = minf(d / 343.0, 1.2)
	for entry: Array in FW_SOUNDS[effect]:
		var fx: String = String(entry[0])
		var when: int = int(entry[1])
		if fast and fx == "fw_whistle":
			continue
		var wait: float = travel * scale
		if when >= 1:
			wait += rise * scale
		if when == 2:
			wait += 0.12 * scale
		var gain: float = g * float(entry[2]) * (0.6 if fast and fx == "fw_thump" else 1.0)
		var pitch: float = float(entry[3])
		if fx == "fw_thump":
			pitch *= clampf(1.25 - size / 40.0, 0.8, 1.2)
			if d > 90.0:
				fx = "fw_thump_far"
		_add_shot(fx, wait, gain, pitch)


func _add_shot(stream: String, wait: float, gain: float, pitch: float) -> void:
	for sh: Shot in _shots:
		if not sh.live:
			sh.live = true
			sh.wait = wait
			sh.stream = stream
			sh.gain = gain
			sh.pitch = pitch
			return
	fw_dropped += 1


func _run_shots(delta: float) -> void:
	# The editor pauses the park but its preview runs in real time.
	if paused and _preview_id == "":
		return
	for sh: Shot in _shots:
		if not sh.live:
			continue
		sh.wait -= delta
		if sh.wait <= 0.0:
			sh.live = false
			_fw_play(sh.stream, sh.gain, sh.pitch)


## Plays a firework sound on a free voice. With none free it is dropped, so a big finale never piles up.
func _fw_play(fx: String, gain: float, pitch: float) -> void:
	var stream: AudioStreamWAV = sounds.get(fx)
	if stream == null:
		_need(fx)
		return
	_used_at[fx] = _clock
	if gain < 0.01:
		return
	var slot: int = -1
	for i: int in _fw_ends.size():
		if _fw_ends[i] <= _clock:
			slot = i
			break
	if slot < 0:
		fw_dropped += 1
		return
	_fw_ends[slot] = _clock + stream.get_length() / maxf(pitch, 0.1)
	fw_played += 1
	last_fw = fx
	if is_inside_tree():
		var p: AudioStreamPlayer = _fw[slot]
		p.stream = stream
		p.volume_db = linear_to_db(clampf(gain, 0.01, 1.0))
		p.pitch_scale = pitch
		p.play()


## A ride crash is a soft cartoon bump, never a bang. Heard a little even from far away.
func _on_crash(data: Variant) -> void:
	if not data is Dictionary:
		return
	var d: Dictionary = data
	var at: Vector3 = d["pos"] if d.get("pos") is Vector3 else _focus
	var g: float = _falloff(_flat_dist(at))
	if _riding and int(d.get("ride", -1)) == _ride_id:
		g = 1.0
	_play_shot("crash", maxf(g, 0.3) * 0.8)


## A one shot on the three shared voices.
func _play_shot(stream_name: String, gain: float, pitch: float = 1.0) -> void:
	var stream: AudioStreamWAV = sounds.get(stream_name)
	if stream == null:
		_need(stream_name)
		return
	last_shot = stream_name
	_used_at[stream_name] = _clock
	shot_count += 1
	if not is_inside_tree():
		return
	var p: AudioStreamPlayer = _cheers[_cheer_next]
	_cheer_next = (_cheer_next + 1) % _cheers.size()
	p.stream = stream
	p.volume_db = linear_to_db(clampf(gain, 0.01, 1.0))
	p.pitch_scale = pitch
	p.play()


# Listening range --------------------------------------------------------------

## Metres from the focus within which sounds are heard, from the zoom
## (zoom is screen dp per tile, so a larger value means closer).
func hearing_radius() -> float:
	return clampf(1600.0 / _zoom, 16.0, 140.0)


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - _focus.x, p.z - _focus.z).length()


func _falloff(dist: float) -> float:
	var g: float = 1.0 - dist / (hearing_radius() * 1.3)
	if g <= 0.0:
		return 0.0
	return g * g


# Ride planning ------------------------------------------------------------------

func _want(key: int, stream: String, gain: float, pitch: float) -> void:
	if _want_count >= _wants.size() or gain < 0.01:
		return
	var w: Want = _wants[_want_count]
	_want_count += 1
	if stream.begins_with("fam_"):
		_used_at[stream] = _clock
		if not sounds.has(stream):
			_need(stream)
	w.key = key
	w.stream = stream
	w.gain = gain
	w.pitch = pitch


# Works out which ride loops should sound, and sets voice targets.
func _plan_rides(dt: float) -> void:
	_want_count = 0
	_train_near = 0.0
	var live: bool = _park != null and not paused and not sounds.is_empty()
	if live:
		var ids: PackedInt32Array = _park.rides.ids
		for id: int in ids:
			if _riding and id == _ride_id:
				continue
			var ride: Ride = _park.rides.ride(id)
			if ride == null or ride.def == null:
				continue
			var running: bool = ride.state == Ride.State.OPEN or ride.state == Ride.State.TESTING
			if ride.track != null and running:
				_plan_tracked(ride, dt)
			elif ride.track == null and ride.state == Ride.State.OPEN and ride.phase == Ride.Phase.RUNNING:
				_plan_flat(ride)
		_plan_extras()
		if _riding:
			_plan_cab(dt)
	_choose_voices()


# Picks the loudest wishes and hands them to voices.
func _choose_voices() -> void:
	var n: int = _want_count
	for i: int in n:
		_order[i] = i
	# Insertion sort, loudest first. At most a few dozen entries.
	for i: int in range(1, n):
		var cur: int = _order[i]
		var j: int = i - 1
		while j >= 0 and _wants[_order[j]].gain < _wants[cur].gain:
			_order[j + 1] = _order[j]
			j -= 1
		_order[j + 1] = cur
	var take: int = mini(n, MAX_LOOP_VOICES)
	for v: LoopVoice in _loops:
		v.target = 0.0
	for i: int in take:
		var w: Want = _wants[_order[i]]
		if not sounds.has(w.stream):
			_need(w.stream)
			continue
		var voice: LoopVoice = _voice_for(w.key, take)
		if voice == null:
			continue
		if voice.key != w.key or voice.stream_name != w.stream:
			voice.key = w.key
			voice.stream_name = w.stream
			voice.gain = 0.0
			_start(voice, sounds[w.stream])
		voice.target = w.gain
		voice.pitch = w.pitch


func _voice_for(key: int, take: int) -> LoopVoice:
	for v: LoopVoice in _loops:
		if v.key == key:
			return v
	for v: LoopVoice in _loops:
		if v.key == KEY_NONE or not v.active:
			return v
	for v: LoopVoice in _loops:
		var wanted: bool = false
		for i: int in take:
			if _wants[_order[i]].key == v.key:
				wanted = true
		if not wanted:
			return v
	return null


func _flat_center(ride: Ride) -> Vector3:
	var size: Vector2i = ride.def.footprint
	return Vector3((float(ride.tile.x) + float(size.x) * 0.5) * TILE_M, 0.0, (float(ride.tile.y) + float(size.y) * 0.5) * TILE_M)


func _is_tower(ride: Ride) -> bool:
	return TOWERS.has(ride.def.id) or RideFamilies.of(ride.def) == "tower"


func _is_swinger(ride: Ride) -> bool:
	return SWINGERS.has(ride.def.id) or RideFamilies.of(ride.def) == "swing"


func _flat_stream(ride: Ride) -> String:
	var family: String = RideFamilies.of(ride.def)
	if family != "":
		return RideFamilies.stream_of(family)
	return FLAT_STREAMS.get(ride.def.id, "cups")


## Every sound a ride can ask for, in the order the player is likely to need them. A silent ride gives none.
func ride_sounds(ride: Ride) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if ride == null or ride.def == null:
		return out
	if ride.def.kind != "tracked" and ride.track == null:
		var flat: String = _flat_stream(ride)
		if flat != "":
			out.append(flat)
		if _is_tower(ride):
			out.append("tower_drop")
			out.append_array(PackedStringArray(["scream_group", "scream"]))
		if RideFamilies.of(ride.def) == "launch":
			out.append("fx_whoosh")
			out.append_array(PackedStringArray(["scream_group", "scream"]))
		if _is_swinger(ride):
			out.append("swoosh")
		return out
	var look: String = _look_of(ride)
	out.append_array(_sounds_of(ride))
	if look == "railway":
		out.append_array(PackedStringArray(["chuff", "whistle"]))
	elif look == "cable":
		out.append("cable")
	elif WATER_LOOKS.has(look):
		out.append("splash")
		if look == "splash_channel":
			out.append("splash_big")
	if look == "kart_track":
		out.append("cheer")
	if LOOK_REF.has(look):
		out.append(GIGGLE)
	else:
		out.append_array(PackedStringArray(["scream", "scream_high", "scream_short", "scream_group"]))
	if look == "show_tunnel":
		out.append_array(STORY_SOUNDS)
	out.append("photo")
	return out


func _plan_flat(ride: Ride) -> void:
	var stream: String = _flat_stream(ride)
	if stream == "":
		return
	var g: float = _falloff(_flat_dist(_flat_center(ride)))
	if g < 0.02:
		return
	if stream == "organ":
		g *= 0.9
	elif stream == "fountain" or stream == "belt":
		g *= 0.6
	elif stream == "wheel_tune":
		g *= 0.7
	elif stream == "whine":
		g *= 0.4
	var id: String = ride.def.id
	if QUIET_SHOTS.has(stream):
		_plan_quiet(ride, g, stream)
		return
	if _is_tower(ride):
		_plan_tower(ride, g)
		return
	if RideFamilies.of(ride.def) == "launch":
		_plan_tower(ride, g, "fx_whoosh")
		return
	if _is_swinger(ride):
		_plan_swing(ride, g, stream)
		return
	_want(ride.id * 100 + 1, stream, g, 1.0)


## A quiet attraction: one short sound at long, uneven gaps, only when the ride is heard.
func _plan_quiet(ride: Ride, g: float, stream: String) -> void:
	if not _quiet_next.has(ride.id):
		_quiet_next[ride.id] = _adv_game + _rng.randf_range(QUIET_FIRST_MIN, QUIET_FIRST_MAX)
	if _adv_game < _quiet_next[ride.id]:
		return
	_quiet_next[ride.id] = _adv_game + _rng.randf_range(QUIET_GAP_MIN, QUIET_GAP_MAX)
	_play_shot(stream, g * float(QUIET_SHOTS[stream]), _rng.randf_range(0.94, 1.06))


## How far through its run a flat ride is, 0 to 1.
func _run_progress(ride: Ride) -> float:
	var span: int = ride.phase_end - ride.phase_start
	if span <= 0 or _park == null:
		return 0.0
	return clampf(float(_park.clock.tick - ride.phase_start) / float(span), 0.0, 1.0)


## A tower: the motor and ticks of the climb, then a short silence, then one shot of air and brakes.
func _plan_tower(ride: Ride, g: float, drop_sound: String = "tower_drop") -> void:
	var p: float = _run_progress(ride)
	var stage: int = 0 if p < TOWER_HOLD_AT else (1 if p < TOWER_DROP_AT else 2)
	var before: int = _tower_stage.get(ride.id, 0)
	_tower_stage[ride.id] = stage
	if stage == 2 and before != 2:
		_play_shot(drop_sound, g * 0.95)
		_rider_burst(ride, ride.id * 64 + 63, 1.0, g)
	if stage == 0:
		_want(ride.id * 100 + 1, "tower_climb", g * 0.7, 0.9 + 0.2 * p)


## A swinging ride: the creak of the frame, and a swoosh that swells and pitches with the speed of the swing.
func _plan_swing(ride: Ride, g: float, stream: String) -> void:
	var p: float = _run_progress(ride)
	var secs: float = float(_park.clock.tick - ride.phase_start) / 20.0
	var amp: float = sqrt(maxf(sin(PI * p), 0.0))
	var speed: float = absf(cos(TAU * secs / SWING_SECONDS)) * amp
	_want(ride.id * 100 + 1, stream, g * 0.5, 1.0)
	_want(ride.id * 100 + 2, "swoosh", g * 0.9 * speed, 0.75 + 0.6 * speed)


## The track look of a ride's def, such as "wood" or "steel_tube".
func _look_of(ride: Ride) -> String:
	var def_id: String = ride.def.id
	if _look_cache.has(def_id):
		return _look_cache[def_id]
	var look: String = String(ride.def.model_params.get("track_look", "steel_tube"))
	if not TRACK_SOUNDS.has(look):
		look = "steel_tube"
	_look_cache[def_id] = look
	return look


func _plan_tracked(ride: Ride, dt: float) -> void:
	var track: TrackRide = ride.track
	var look: String = _look_of(ride)
	var snd: PackedStringArray = _sounds_of(ride)
	var strong: bool = not LOOK_REF.has(look)
	var best_speed: float = 0.0
	var best_gain: float = 0.0
	var lift_gain: float = 0.0
	var brake_gain: float = 0.0
	var whine_gain: float = 0.0
	var water: bool = WATER_LOOKS.has(look)
	var cable_gain: float = 0.0
	for train: int in mini(track.train_count, track.trains.size()):
		var v: float = track.speed(train)
		var pos: Vector3
		if track.segments.is_empty():
			pos = Vector3(float(track.station_tile.x) * TILE_M, 0.0, float(track.station_tile.y) * TILE_M)
		else:
			pos = track.engine_transform(train).origin if track.engine_length > 0.0 else track.car_transform(train, 0).origin
		var g: float = _falloff(_flat_dist(pos))
		var skey: int = ride.id * 64 + train
		_track_fx(track, train, skey, g)
		cable_gain = maxf(cable_gain, g)
		if look == "kart_track" and train < track.trains.size():
			var before: int = _laps_left.get(skey, 0)
			var now_left: int = track.trains[train].laps_left
			_laps_left[skey] = now_left
			if before == 0 and now_left > 0:
				_race_won.erase(ride.id)
			elif before > 0 and now_left == 0 and not _race_won.get(ride.id, false):
				# The first kart over the line takes the race. Only that one gets the cheer.
				_race_won[ride.id] = true
				if g >= 0.02:
					_play_shot("cheer", g * 0.6, 1.25)
		# The top of the lift: a short hush, then the drop with screams.
		var on_lift: bool = track.train_on_lift(train)
		if _was_lift.get(skey, false) and not on_lift and v > 0.4:
			_crest_until[skey] = _clock + CREST_HUSH_S
			_drop_pending[skey] = true
		_was_lift[skey] = on_lift
		var hushed: bool = _clock < float(_crest_until.get(skey, 0.0))
		if _drop_pending.get(skey, false) and not hushed:
			_drop_pending[skey] = false
			_rider_burst(ride, skey, 1.0, maxf(g, 0.2))
		var hush: float = 0.1 if hushed else 1.0
		if strong and v > 1.0:
			_train_near = maxf(_train_near, g * clampf(v / 10.0, 0.0, 1.0))
		var was_still: bool = _still.get(skey, true)
		if v < 0.1:
			_still[skey] = true
		elif v >= 0.4:
			_still[skey] = false
		var photo_now: bool = _photo_at(track, train)
		var was_photo: bool = _photo_in.get(skey, false)
		_photo_in[skey] = photo_now
		var old: float = _slow_speed.get(skey, v)
		var slow: float = old + (v - old) * minf(1.0, dt / 0.6)
		_slow_speed[skey] = slow
		# The slow average lags the speed, so this is about the acceleration in m/s2.
		var accel: float = (v - old) / 0.6
		var hi: float = 0.0
		var vy: float = 0.0
		if water:
			hi = maxf(pos.y, maxf(float(_hi.get(skey, pos.y)) - dt * 0.5, pos.y))
			_hi[skey] = hi
			vy = (pos.y - float(_prev_y.get(skey, pos.y))) / maxf(dt, 0.01)
			_prev_y[skey] = pos.y
		if g < 0.02 or v < 0.4:
			continue
		if photo_now and not was_photo and _cool(skey * 8 + 1, PHOTO_GAP):
			_play_shot("photo", g * 0.7)
		if look == "railway" and was_still and _cool(skey * 8 + 2, WHISTLE_GAP):
			_play_shot("whistle", g * 0.8)
		if water and splash_hit(hi - pos.y, vy, v) and _cool(skey * 8 + 3, SPLASH_GAP):
			_hi[skey] = pos.y
			_play_shot("splash_big" if _pool_here(track, train) else "splash", g * 0.8, clampf(1.15 - v / 40.0, 0.8, 1.15))
		if on_lift:
			lift_gain = maxf(lift_gain, g * 1.0)
		if accel < -3.2 and v > 1.2:
			brake_gain = maxf(brake_gain, g * clampf(-accel / 7.0, 0.0, 1.0) * clampf(v / 8.0, 0.0, 1.0) * 1.1)
		if LAUNCH_LOOKS.has(look) and accel > 2.0 and v > 2.0:
			whine_gain = maxf(whine_gain, g * clampf(accel / 8.0, 0.0, 1.0) * 0.6)
		if g * hush * v > best_gain * best_speed:
			best_speed = v
			best_gain = g * hush
		var drop_waiting: bool = _drop_pending.get(skey, false)
		if v > 8.0 and accel > 3.0 and not on_lift and not drop_waiting and _clock >= float(_cheer_cooldown.get(skey, 0.0)):
			_cheer_cooldown[skey] = _clock + 6.0
			_burst(ride, skey, clampf(accel / 12.0, 0.3, 0.75), g)
		# Airtime: the track bends away under the train faster than gravity pulls it down.
		var vy_now: float = (pos.y - float(_air_y.get(skey, pos.y))) / maxf(dt, 0.01)
		var ay: float = (vy_now - float(_air_vy.get(skey, 0.0))) / maxf(dt, 0.01)
		_air_y[skey] = pos.y
		_air_vy[skey] = vy_now
		if ay < AIR_ACCEL and v > AIR_MIN_SPEED and not on_lift and not drop_waiting and _clock >= float(_air_at.get(skey, 0.0)):
			_air_at[skey] = _clock + AIR_GAP_S
			_rider_burst(ride, skey, clampf(-ay / 18.0, 0.4, 0.75), g)
	var base: int = ride.id * 100
	_want(base + 2, snd[1], lift_gain, 1.0)
	_want(base + 4, "brake", brake_gain, 1.0)
	_want(base + 5, "whine", whine_gain, clampf(0.6 + best_speed / 40.0, 0.6, 1.5))
	if look == "cable":
		# The cable never stops, even with no chair in sight.
		_want(base + 7, "cable", cable_gain * 0.7, 1.0)
	if best_speed > 0.4:
		var ref: float = LOOK_REF.get(look, 0.0)
		if ref > 0.0:
			var trim: float = LOOK_TRIM.get(look, 1.0)
			_want(base + 3, snd[0], best_gain * trim * pow(clampf(best_speed / ref, 0.0, 1.0), 0.8), clampf(0.7 + 0.8 * best_speed / ref, 0.7, 1.5))
			if look == "railway":
				# Chuffs that quicken with the engine's speed.
				_want(base + 6, "chuff", best_gain * pow(clampf(best_speed / ref, 0.0, 1.0), 0.6) * 0.9, clampf(0.45 + 1.1 * best_speed / ref, 0.45, 1.7))
		else:
			var level: float = pow(clampf(best_speed / 25.0, 0.0, 1.0), 0.8)
			_want(base + 3, snd[0], best_gain * level, clampf(0.7 + best_speed / 30.0, 0.7, 1.6))


# On the ride camera: the sounds of the seat, not of the distance.
func _plan_cab(dt: float) -> void:
	var ride: Ride = _park.rides.ride(_ride_id)
	var v: float = _ride_speed
	if dt > 0.0:
		_cab_accel += ((v - _cab_prev) / dt - _cab_accel) * 0.4
	_cab_prev = v
	if ride == null or ride.def == null:
		return
	_want(KEY_CAB_WIND, "wind", pow(clampf(v / 30.0, 0.0, 1.0), 1.2) * 0.8, clampf(0.8 + v / 45.0, 0.8, 1.6))
	if ride.track == null:
		var motor: String = _flat_stream(ride)
		if motor != "" and ride.phase == Ride.Phase.RUNNING:
			_want(KEY_CAB_MOTOR, motor, 0.7, 1.0)
		return
	var track: TrackRide = ride.track
	var look: String = _look_of(ride)
	var snd: PackedStringArray = sounds_for_look(look)
	var ref: float = LOOK_REF.get(look, 0.0)
	if v > 0.3:
		if ref > 0.0:
			_want(KEY_CAB_RUMBLE, snd[0], pow(clampf(v / (ref * 0.8), 0.0, 1.0), 0.6) * 0.75 * LOOK_TRIM.get(look, 1.0), clampf(0.7 + 0.8 * v / ref, 0.7, 1.5))
			if look == "railway":
				_want(KEY_CAB_CHUFF, "chuff", pow(clampf(v / (ref * 0.8), 0.0, 1.0), 0.6) * 0.7, clampf(0.45 + 1.1 * v / ref, 0.45, 1.7))
		else:
			_want(KEY_CAB_RUMBLE, snd[0], pow(clampf(v / 20.0, 0.0, 1.0), 0.6) * 0.75, clampf(0.7 + v / 32.0, 0.7, 1.6))
	if look == "cable":
		_want(KEY_CAB_CABLE, "cable", 0.6, 1.0)
	if WATER_LOOKS.has(look):
		_cab_hi = maxf(_ride_pos.y, maxf(_cab_hi - dt * 0.5, _ride_pos.y))
		var cab_vy: float = (_ride_pos.y - _cab_prev_y) / maxf(dt, 0.01) if dt > 0.0 else 0.0
		_cab_prev_y = _ride_pos.y
		if splash_hit(_cab_hi - _ride_pos.y, cab_vy, v) and _clock >= _cab_splash_at:
			_cab_splash_at = _clock + SPLASH_GAP
			_cab_hi = _ride_pos.y
			var mine_t: int = _nearest_train(track)
			_play_shot("splash_big" if mine_t >= 0 and _pool_here(track, mine_t) else "splash", 0.9, clampf(1.15 - v / 40.0, 0.8, 1.15))
	_tunnel_goal = _tunnel_depth(track)
	var mine: int = _nearest_train(track)
	if mine >= 0:
		var here: bool = _photo_at(track, mine)
		if here and not _cab_photo and _clock >= _cab_photo_at:
			_cab_photo_at = _clock + PHOTO_GAP
			_play_shot("photo", 0.8)
		_cab_photo = here
	if look == "show_tunnel" and mine >= 0:
		_story_in_cab(ride, track, mine)
	if look == "railway" and _cab_still and v >= 0.4 and _clock >= _cab_whistle_at:
		_cab_whistle_at = _clock + WHISTLE_GAP
		_play_shot("whistle", 0.8)
	if v < 0.1:
		_cab_still = true
	elif v >= 0.4:
		_cab_still = false
	if mine >= 0 and track.train_on_lift(mine):
		_want(KEY_CAB_LIFT, snd[1], 0.9, 1.0)
	if _cab_accel < -3.2 and v > 1.2:
		_want(KEY_CAB_BRAKE, "brake", clampf(-_cab_accel / 7.0, 0.0, 1.0) * clampf(v / 8.0, 0.0, 1.0) * 0.8, 1.0)
	if LAUNCH_LOOKS.has(look) and _cab_accel > 2.0 and v > 2.0:
		_want(KEY_CAB_WHINE, "whine", clampf(_cab_accel / 8.0, 0.0, 1.0) * 0.6, clampf(0.6 + v / 40.0, 0.6, 1.5))
	var on_lift: bool = mine >= 0 and track.train_on_lift(mine)
	if _cab_was_lift and not on_lift and v > 0.4:
		_cab_drop_at = _clock + CREST_HUSH_S
	_cab_was_lift = on_lift
	if _cab_drop_at > 0.0 and _clock >= _cab_drop_at:
		_cab_drop_at = 0.0
		_rider_burst(ride, -1, 1.0, 1.0)
	if v > 8.0 and _cab_accel > 3.0 and not on_lift and _cab_drop_at == 0.0 and _clock >= _cab_scream_at:
		_cab_scream_at = _clock + 5.0
		_rider_burst(ride, -1, clampf(_cab_accel / 12.0, 0.3, 0.75), 1.0)
	var cab_vy_now: float = (_ride_pos.y - _cab_air_y) / maxf(dt, 0.01) if dt > 0.0 else 0.0
	var cab_ay: float = (cab_vy_now - _cab_air_vy) / maxf(dt, 0.01) if dt > 0.0 else 0.0
	_cab_air_y = _ride_pos.y
	_cab_air_vy = cab_vy_now
	if cab_ay < AIR_ACCEL and v > AIR_MIN_SPEED and not on_lift and _cab_drop_at == 0.0 and _clock >= _cab_air_at:
		_cab_air_at = _clock + AIR_GAP_S
		_rider_burst(ride, -1, clampf(-cab_ay / 18.0, 0.4, 0.75), 1.0)


## The story ride: a scene sounds once as the car comes up to it, then waits 20 s so a second lap is not nagged.
func _story_in_cab(ride: Ride, track: TrackRide, train: int) -> void:
	for scene_sound: String in STORY_SOUNDS:
		_need(scene_sound)
	if not _story_places.has(ride.id) or _story_seg.get(ride.id, -1) != track.segments.size():
		_story_places[ride.id] = StoryScenes.places(track, 0.0)
		_story_seg[ride.id] = track.segments.size()
	var at: Vector3 = track.car_transform(train, 0).origin
	var places: Array = _story_places[ride.id]
	for k: int in places.size():
		var entry: Array = places[k]
		var xf: Transform3D = entry[1]
		var key: int = ride.id * 16 + k
		if xf.origin.distance_to(at) < 3.2 and _clock >= float(_story_at.get(key, 0.0)):
			_story_at[key] = _clock + 20.0
			var name: String = "story_" + String(entry[0])
			if sounds.has(name):
				_play_shot(name, 0.85)
			else:
				_need(name)


## Handymen sweeping near the camera, a fair organ, a lighthouse horn at dusk or in rain, a clock that strikes.
func _plan_extras() -> void:
	var reach: float = minf(hearing_radius() * 0.6, SWEEP_REACH)
	var sweepers: float = 0.0
	if _park.staff != null:
		for id: int in _park.staff.ids:
			var m: StaffMember = _park.staff.member(id)
			if m == null or m.kind != "handyman" or m.state != StaffMember.State.WORKING:
				continue
			var d: float = _flat_dist(m.seg_b)
			if d < reach:
				sweepers += (1.0 - d / reach) * (1.0 - d / reach)
	_want(KEY_SWEEP, "sweep", clampf(sweepers, 0.0, 1.0) * 0.5, 1.0)
	var organ: float = _water_near(_organs)
	if organ > 0.01:
		_want(KEY_ORGAN, "organ", organ * 0.5, 1.0)
	var dusk: bool = _night_now() > 0.5 or (_park.weather.is_on() and _park.weather.raining())
	if dusk and _beacons.size() > 0 and _clock >= _light_at:
		var g: float = _water_near(_beacons)
		if g > 0.0:
			_light_at = _clock + LIGHT_GAP_S
			_play_shot("foghorn", g * 0.8)
	var hour: int = (_park.clock.tick % SimClock.TICKS_PER_DAY) * 24 / SimClock.TICKS_PER_DAY
	if _last_hour >= 0 and hour != _last_hour and _clocks.size() > 0:
		var gc: float = _water_near(_clocks)
		if gc > 0.0 and _alive_gate():
			_play_shot("clock_chime", gc * 0.8)
	_last_hour = hour
	# One rooster at dawn, from the nearest farm thing.
	var night_now: float = _night_now()
	if _prev_night >= 0.5 and night_now < 0.5 and _farms.size() > 0:
		var gf: float = _water_near(_farms)
		if gf > 0.0 and _alive_gate():
			_play_shot("rooster", gf * 0.7)
	_prev_night = night_now


# The train closest to the listener, or -1 for none.
func _nearest_train(track: TrackRide) -> int:
	if track.segments.is_empty():
		return -1
	var best: int = -1
	var best_d: float = INF
	for train: int in mini(track.train_count, track.trains.size()):
		var d: float = track.car_transform(train, 0).origin.distance_squared_to(_focus)
		if d < best_d:
			best_d = d
			best = train
	return best


# A drop is seen from the park: far away is a cheer, near is a scream.
func _burst(ride: Ride, key: int, intensity: float, g: float) -> void:
	if g > 0.5 or LOOK_REF.has(_look_of(ride)):
		_rider_burst(ride, key, intensity, g)
	elif _riders_aboard(ride) > 0:
		_play_burst("cheer", clampf(g, 0.05, 1.0) * 0.8)


## How many seats of a ride have a guest in them.
func _riders_aboard(ride: Ride) -> int:
	var n: int = 0
	for guest: int in ride.riders:
		if guest != 0:
			n += 1
	return n


## The riders of a ride shout. intensity is 0 to 1: a hill is 0.4, a big drop 1. A short yelp for a little lift,
## the full chorus for the first drop with a full train, laughter on a gentle ride. Nobody aboard, no sound.
func _rider_burst(ride: Ride, key: int, intensity: float, g: float, gentle: bool = false) -> void:
	if g < 0.05 or _clock < float(_scream_hold.get(key, 0.0)):
		return
	var aboard: int = _riders_aboard(ride)
	if aboard == 0:
		return
	_scream_hold[key] = _clock + SCREAM_HOLD_S
	var fill: float = clampf(float(aboard) / float(maxi(ride.riders.size(), 1)), 0.0, 1.0)
	var gain: float = g * (0.3 + 0.7 * intensity) * (0.55 + 0.45 * fill)
	var voice: String = GIGGLE
	if not (gentle or (ride.track != null and LOOK_REF.has(_look_of(ride)))):
		var at: int = 0
		if intensity >= 0.8:
			at = 3 if aboard >= 3 else 2
		elif intensity >= 0.55:
			at = 1 + _rng.randi_range(0, 1)
		voice = SCREAMS[at]
	else:
		gain *= 0.6
	_play_burst(voice, minf(gain, 1.0), _rng.randf_range(0.93, 1.1))


func _play_burst(stream_name: String, gain: float, pitch: float = 1.0) -> void:
	if paused:
		return
	burst_count += 1
	last_burst = stream_name
	if not is_inside_tree():
		return
	var stream: AudioStreamWAV = sounds.get(stream_name)
	if stream == null:
		_need(stream_name)
		return
	var p: AudioStreamPlayer = _cheers[_cheer_next]
	_cheer_next = (_cheer_next + 1) % _cheers.size()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(gain, 0.01))
	p.pitch_scale = pitch
	p.play()


## How loud the crowd is for this many guests near the camera, 0 to 1. A full murmur at 60 is 0.36. Above that it
## grows slowly: 300 guests give 0.57 and 1000 give 0.81, 3 dB more.
static func crowd_level(near: int) -> float:
	if near <= 60:
		return clampf(sqrt(float(near) / 60.0), 0.0, 1.0) * 0.36
	return clampf(0.36 * pow(float(near) / 60.0, 0.29), 0.0, 1.0)


func _plan_crowd() -> void:
	_crowd_target = 0.0
	_busy = 0.0
	_kids_target = 0.0
	if _park == null or paused or not sounds.has("crowd"):
		return
	var radius: float = hearing_radius()
	var near: int = 0
	var kids: int = 0
	var guests: GuestStore = _park.guests
	for id: int in guests.ids:
		var g: Guest = guests.guest(id)
		if g == null:
			continue
		var p: Vector3 = g.seg_b
		if absf(p.x - _focus.x) < radius and absf(p.z - _focus.z) < radius:
			near += 1
			if g.age_band == 0:
				kids += 1
	# Children laugh near the rides for small ones and in busy places.
	if kids > 0 or near >= 40:
		_kids_target = clampf(float(kids) / 6.0, 0.0, 1.0) * 0.6 + clampf(float(near - 40) / 80.0, 0.0, 1.0) * 0.15
		if _kids_target > 0.01:
			_need("kids")
	# Around 60 guests in view is a full murmur. Snow hushes it.
	_busy = clampf(float(near) / 60.0, 0.0, 1.0)
	_crowd_target = crowd_level(near)
	if _park.weather.is_on() and _park.weather.snow():
		_crowd_target *= 0.7
		_kids_target *= 0.5
	if near >= 8:
		_need("crowd2")


# Weather and water ----------------------------------------------------------------

## Sets the ambient targets from the weather, the season, the hour and the
## nearest water. Runs twice a second.
func _plan_ambient() -> void:
	_amb_target.fill(0.0)
	if _park == null or sounds.is_empty():
		return
	var w: Weather = _park.weather
	var night: float = _night_now()
	var season: int = Weather.season_of(_park.clock.month())
	var wet: bool = false
	var wind: float = 0.0
	if w.is_on():
		var k: int = w.kind
		wind = WIND_BY_KIND[k]
		wet = w.raining()
		if wet and w.snow():
			_amb_target[AMB_HUSH] = HUSH_BY_KIND[k]
			wind *= 0.7
		elif wet:
			_amb_target[AMB_RAIN] = RAIN_BY_KIND[k]
	if season == 3:
		wind += 0.05
	_amb_target[AMB_WIND] = clampf(wind, 0.0, 1.0)
	# Birds on clear days, crickets on clear nights. Fewer in winter.
	var calm: float = 0.0 if wet else (1.0 if not w.is_on() or w.kind <= Weather.Kind.PARTLY_CLOUDY else 0.4)
	var bird_season: float = BIRDS_BY_SEASON[season]
	var cricket_season: float = CRICKETS_BY_SEASON[season]
	_amb_target[AMB_BIRDS] = calm * bird_season * pow(1.0 - clampf(night, 0.0, 1.0), 2.0)
	_amb_target[AMB_CRICKETS] = calm * cricket_season * clampf(night * 1.4 - 0.2, 0.0, 1.0)
	if _riding:
		# The seat has its own wind. Keep the rest of the world soft.
		_amb_target[AMB_BIRDS] = 0.0
		_amb_target[AMB_CRICKETS] = 0.0
		_amb_target[AMB_RAIN] *= 0.6
		_amb_target[AMB_WIND] *= 0.4
	_scan_water()
	# A quiet bed under every night, whatever the weather, so the dark is never dead air.
	_amb_target[AMB_NIGHT] = clampf(night * 1.3 - 0.15, 0.0, 1.0) * (0.5 if _riding else 1.0)
	_scan_misters()
	if _misters.size() > 0 and w.temperature >= 24:
		_amb_target[AMB_MISTER] = _water_near(_misters)
		_need("mister_hiss")
	_amb_target[AMB_FOUNTAIN] = _water_near(_fountains)
	_amb_target[AMB_FALL] = _water_near(_falls)


## Remembers where fountains and waterfalls are. Looks again when the number
## of scenery items changes, or every ten seconds.
func _scan_water() -> void:
	var world: World = _park.world
	if _water_at < 0:
		_water_age += CROWD_INTERVAL
		if world.scenery_ids.size() == _water_count and _water_age < 10.0:
			return
		_water_count = world.scenery_ids.size()
		_water_age = 0.0
		_water_at = 0
		_water_tmp.clear()
		for k: int in 6:
			_water_tmp.append(PackedVector3Array())
	# A slice of the scenery at a time, so a big park never costs a frame much.
	var ids: PackedInt32Array = world.scenery_ids
	var stop: int = mini(_water_at + SCAN_SLICE, ids.size())
	while _water_at < stop:
		var id: int = ids[_water_at]
		_water_at += 1
		if not world.scenery.has(id):
			continue
		var item: Dictionary = world.scenery[id]
		var kind: int = WATER_DEFS.get(String(item.get("def", "")), -1)
		if kind < 0:
			continue
		var tile: Vector2i = item["tile"]
		var half: float = float(int(item.get("size", 1))) * 0.5
		_water_tmp[mini(kind, 5)].append(Vector3((float(tile.x) + half) * TILE_M, 0.0, (float(tile.y) + half) * TILE_M))
	if _water_at >= ids.size():
		_fountains = _water_tmp[0]
		_falls = _water_tmp[1]
		_beacons = _water_tmp[2]
		_clocks = _water_tmp[3]
		_organs = _water_tmp[4]
		_farms = _water_tmp[5]
		_water_at = -1


## 0 to 1 by the distance to the nearest of the points. Water is heard from
## less far than a ride: about 28 m at most.
func _water_near(points: PackedVector3Array) -> float:
	var reach: float = minf(hearing_radius() * 0.6, 28.0)
	var best: float = INF
	for p: Vector3 in points:
		best = minf(best, _flat_dist(p))
	if best >= reach:
		return 0.0
	var g: float = 1.0 - best / reach
	return g * g


# Voices ---------------------------------------------------------------------------

# Moves every voice toward its target, a little each frame.
func _fade_voices(delta: float) -> void:
	var step: float = clampf(delta * 3.0, 0.0, 1.0)
	for v: LoopVoice in _loops:
		_ease(v, step)
	# Two murmurs of different length (5 s and 7.3 s) drift in and out of each other, and their loudness
	# wanders slowly, so an hour of play does not repeat in any way you can hear.
	var wander: float = 0.88 + 0.12 * sin(_clock * 0.23) * sin(_clock * 0.071 + 1.0)
	# A passing train takes the foreground: the crowd ducks under it and comes back slowly.
	var duck_goal: float = clampf(_train_near, 0.0, 1.0) * TRAIN_DUCK
	_train_duck += (duck_goal - _train_duck) * clampf(delta * (4.0 if duck_goal > _train_duck else 0.8), 0.0, 1.0)
	_crowd.target = _crowd_target * wander * (1.0 - _train_duck)
	if _crowd.target > 0.01 and not _crowd.active and sounds.has("crowd"):
		_start(_crowd, sounds["crowd"])
	_ease(_crowd, step)
	_crowd2.target = _crowd_target * 0.55 * (1.12 - wander + 0.88) * (1.0 - _train_duck)
	_crowd2.pitch = 0.94
	if _crowd2.target > 0.01 and not _crowd2.active and sounds.has("crowd2"):
		_start(_crowd2, sounds["crowd2"])
	_ease(_crowd2, step)
	_kids.target = _kids_target * (1.0 - _train_duck)
	_kids.pitch = 1.0 + 0.03 * sin(_clock * 0.13)
	if _kids.target > 0.01 and not _kids.active and sounds.has("kids"):
		_start(_kids, sounds["kids"])
	_ease(_kids, step)


## Weather sounds follow game time: with the game paused they hold where they
## are, and a pause also lowers them. Water follows the camera in real time.
func _fade_ambient(delta: float) -> void:
	var adv: float = _adv_game
	_adv_game = 0.0
	_settle = maxf(_settle - delta, 0.0)
	_duck = move_toward(_duck, 0.35 if paused else 1.0, delta * 1.5)
	var weather_step: float = adv / AMBIENT_FADE_GAME_S
	if _park == null:
		weather_step = delta / 2.0
	if _settle > 0.0:
		weather_step += delta / SETTLE_S
	var water_step: float = clampf(delta * 1.5, 0.0, 1.0)
	var gust: float = 0.85 + 0.15 * sin(_clock * 0.37) * sin(_clock * 0.11 + 1.0)
	for i: int in _amb.size():
		var v: LoopVoice = _amb[i]
		var goal: float = _amb_target[i]
		if i >= AMB_FOUNTAIN and i != AMB_NIGHT:
			v.gain += (goal - v.gain) * water_step
		else:
			v.gain = move_toward(v.gain, goal, weather_step)
		var level: float = v.gain * AMB_CEILING[i] * _duck
		if i == AMB_WIND:
			level *= gust
			v.pitch = 0.6
		if level < 0.002 and goal <= 0.0:
			_halt(v)
			continue
		if not v.active and sounds.has(v.stream_name):
			_start(v, sounds[v.stream_name])
		v.player.volume_db = linear_to_db(maxf(level, 0.0001))
		v.player.pitch_scale = v.pitch if v.pitch > 0.0 else 1.0
	_run_thunder(adv)
	_run_owl(adv)


## A far owl now and then in the deep of a clear night, one call about every minute.
func _run_owl(adv: float) -> void:
	if _park == null or paused or _riding or adv <= 0.0 or _night_now() < 0.8:
		return
	var w: Weather = _park.weather
	if w.is_on() and (w.raining() or w.kind > Weather.Kind.PARTLY_CLOUDY):
		return
	_owl_wait -= adv
	if _owl_wait > 0.0:
		return
	_owl_wait = _rng.randf_range(45.0, 100.0)
	_play_shot("owl", _rng.randf_range(0.2, 0.3), _rng.randf_range(0.93, 1.06))


## A far roll of thunder now and then in a storm, never in snow.
func _run_thunder(adv: float) -> void:
	if _park == null or paused or adv <= 0.0:
		return
	var w: Weather = _park.weather
	if not w.is_on() or w.kind != Weather.Kind.STORM or w.snow():
		return
	_thunder_wait -= adv
	if _thunder_wait > 0.0 or _thunder.playing:
		return
	var stream: AudioStreamWAV = sounds.get("thunder")
	if stream == null:
		return
	_thunder_wait = _rng.randf_range(30.0, 80.0)
	thunder_count += 1
	thunder_gain = _rng.randf_range(0.2, 0.4) * (0.5 if _riding else 1.0)
	if is_inside_tree():
		_thunder.stream = stream
		_thunder.volume_db = linear_to_db(thunder_gain)
		_thunder.play()


func _ease(v: LoopVoice, step: float) -> void:
	v.gain += (v.target - v.gain) * step
	if v.target <= 0.0 and v.gain < 0.003:
		v.gain = 0.0
		_halt(v)
		if v != _crowd and v != _crowd2 and v != _kids:
			v.key = KEY_NONE
		return
	v.player.volume_db = linear_to_db(maxf(v.gain * (LOOP_TRIM if v != _crowd and v != _crowd2 and v != _kids else 1.0), 0.0001))
	v.player.pitch_scale = clampf(v.pitch, 0.5, 2.0)


func _start(v: LoopVoice, stream: AudioStreamWAV) -> void:
	v.active = true
	if is_inside_tree():
		v.player.stream = stream
		v.player.play()


func _halt(v: LoopVoice) -> void:
	if v.active:
		v.active = false
		v.player.stop()


# Ride music --------------------------------------------------------------------

## Looks at every ride and stall with a tune and picks the two nearest the middle of the screen. Nothing plays
## when zoomed far out, at fast speed or while the panel is playing a tune for a listen.
func _plan_ride_music() -> void:
	_rm_goal.fill(0.0)
	if _park == null:
		return
	var open_to_play: bool = _zoom >= RM_MIN_ZOOM and not (_speed_known and _fast) and _audition < 0
	var best: Array[Array] = []
	if open_to_play:
		for id: int in _park.rides.ids:
			var ride: Ride = _park.rides.ride(id)
			if ride == null or ride.def == null or ride.music < 0 or ride.music >= RideMusic.count() or ride.state != Ride.State.OPEN:
				continue
			var d: float = _flat_dist(_flat_center(ride) if ride.track == null else _track_center(ride))
			_offer_tune(best, d, id, ride.music)
		for sid: int in _park.stalls.ids:
			var stall: Stall = _park.stalls.stall(sid)
			if stall == null or not stall.open or stall.music < 0 or stall.music >= RideMusic.count():
				continue
			var at: Vector3 = Vector3((float(stall.tile.x) + 0.5) * TILE_M, 0.0, (float(stall.tile.y) + 0.5) * TILE_M)
			_offer_tune(best, _flat_dist(at), RM_STALL_KEY + sid, stall.music)
	# Two slots: a maker that already has one keeps it, the others take a free one.
	var placed: Array[bool] = [false, false]
	for slot: int in RM_VOICES:
		for entry: Array in best:
			if int(entry[1]) == _rm_owner[slot]:
				_rm_goal[slot] = _tune_gain(float(entry[0]))
				placed[best.find(entry)] = true
	for k: int in best.size():
		if placed[k]:
			continue
		for slot: int in RM_VOICES:
			if _rm_goal[slot] <= 0.0 and (_rm_owner[slot] < 0 or _rm_gain[slot] < 0.03):
				_rm_owner[slot] = int(best[k][1])
				_rm_tune[slot] = int(best[k][2])
				_rm_goal[slot] = _tune_gain(float(best[k][0]))
				if _rm_players[slot].playing:
					_rm_players[slot].stop()
				_rm_gain[slot] = 0.0
				break
	for slot: int in RM_VOICES:
		if _rm_goal[slot] > 0.0 and _rm_tune[slot] >= 0:
			_want_tune(_rm_tune[slot])
	_trim_ride_tunes()
	_trim_idle()


func _track_center(ride: Ride) -> Vector3:
	return Vector3(float(ride.tile.x) * TILE_M, 0.0, float(ride.tile.y) * TILE_M)


## Keeps the nearest two in the list, nearest first.
func _offer_tune(best: Array[Array], dist: float, key: int, tune: int) -> void:
	if _falloff(dist) < 0.05:
		return
	best.append([dist, key, tune])
	best.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	while best.size() > RM_VOICES:
		best.pop_back()


func _is_chosen(best: Array[Array], key: int) -> bool:
	for entry: Array in best:
		if int(entry[1]) == key:
			return true
	return false


func _tune_gain(dist: float) -> float:
	return _falloff(dist) * RM_GAIN


## A tune is wanted: asked for if it is not in memory, and kept for a while.
func _want_tune(tune: int) -> void:
	var name: String = RideMusic.sound_name(tune)
	_rm_wanted[tune] = _clock
	if not sounds.has(name):
		_need(name)


## Lets go of ride tunes that nobody has wanted for a while, so only the ones in use are in memory.
func _trim_ride_tunes() -> void:
	if not _trimming():
		return
	for tune: int in RideMusic.count():
		var name: String = RideMusic.sound_name(tune)
		if not sounds.has(name) and not rare_asked.has(name):
			continue
		if _clock - float(_rm_wanted.get(tune, -1000.0)) < RM_EVICT_S:
			continue
		sounds.erase(name)
		var at: int = rare_asked.find(name)
		if at >= 0:
			rare_asked.remove_at(at)
		bank.forget(name)
		_rare.forget(name)


## Lets go of the one-off sounds that have not been heard for a while.
func _trim_idle() -> void:
	if not _trimming() or _clock < _idle_check:
		return
	_idle_check = _clock + 10.0
	var names: PackedStringArray = IDLE_NAMES.duplicate()
	names.append_array(FamilySounds.NAMES)
	for name: String in names:
		var limit: float = FAMILY_EVICT_S if name.begins_with("fam_") else IDLE_EVICT_S
		if not sounds.has(name) or _clock - float(_used_at.get(name, 0.0)) < limit:
			continue
		sounds.erase(name)
		var at: int = rare_asked.find(name)
		if at >= 0:
			rare_asked.remove_at(at)
		bank.forget(name)
		_rare.forget(name)


## Fades the two ride tunes and the listen to their goals and starts or stops their players.
func _fade_ride_music(delta: float) -> void:
	var loudest: float = 0.0
	for slot: int in RM_VOICES:
		var p: AudioStreamPlayer = _rm_players[slot]
		_rm_gain[slot] = move_toward(_rm_gain[slot], _rm_goal[slot], delta * RM_GAIN / RM_FADE_S)
		if _rm_goal[slot] <= 0.0 and _rm_gain[slot] <= 0.003:
			if p.playing:
				p.stop()
			p.stream = null
			_rm_owner[slot] = -1
			_rm_tune[slot] = -1
			continue
		var stream: AudioStreamWAV = sounds.get(RideMusic.sound_name(_rm_tune[slot])) if _rm_tune[slot] >= 0 else null
		if stream != null and not p.playing and _rm_goal[slot] > 0.0 and is_inside_tree():
			p.stream = stream
			p.volume_db = -60.0
			p.play(fposmod(float(_rm_owner[slot]) * 7.3, stream.get_length()))
		if p.playing:
			p.volume_db = linear_to_db(maxf(_rm_gain[slot], 0.0001))
		loudest = maxf(loudest, _rm_gain[slot])
	_rm_level = clampf(loudest / RM_GAIN, 0.0, 1.0)
	_run_audition()


## The panel plays a tune for a listen. index is 0 to 5, or -1 to stop. It stops by itself after a few seconds.
func audition_tune(index: int) -> void:
	if index < 0 or index >= RideMusic.count():
		_audition = -1
		if _audition_player.playing:
			_audition_player.stop()
		return
	_audition = index
	_audition_until = _clock + AUDITION_S
	_audition_player.stop()
	# The listen takes the place of the ride tunes, so no more than two ride tunes are ever in memory.
	for slot: int in RM_VOICES:
		_rm_players[slot].stop()
		_rm_players[slot].stream = null
		_rm_owner[slot] = -1
		_rm_tune[slot] = -1
		_rm_goal[slot] = 0.0
		_rm_gain[slot] = 0.0
	for tune: int in RideMusic.count():
		if tune != index:
			_rm_wanted[tune] = -1000.0
	_trim_ride_tunes()
	_want_tune(index)


## Which tune the panel is playing for a listen, or -1.
func auditioning() -> int:
	return _audition


func _run_audition() -> void:
	if _audition < 0:
		return
	if _clock >= _audition_until:
		audition_tune(-1)
		return
	_rm_wanted[_audition] = _clock
	var stream: AudioStreamWAV = sounds.get(RideMusic.sound_name(_audition))
	if stream != null and not _audition_player.playing and is_inside_tree():
		_audition_player.stream = stream
		_audition_player.volume_db = linear_to_db(0.55)
		_audition_player.play()
	_rm_level = maxf(_rm_level, 1.0)


# Scenery that comes alive -----------------------------------------------------------

## True when a rooster, a moo or a chime may sound now, and rests the others for a while.
func _alive_gate() -> bool:
	if _clock < _alive_next:
		return false
	_alive_next = _clock + ALIVE_GAP_S
	return true


## The sound of a thing in the park the player tapped, or of its own accord: kind is "fountain", "windmill",
## "hay" (a moo), "rooster", "chime", "tree" or "hedge". pos is where it is (leave it out for near). A rooster,
## a moo and a chime are rare: at most one in twenty seconds between them. The park is never changed.
func play_alive(kind: String, pos: Vector3 = Vector3(INF, 0.0, 0.0)) -> void:
	var table: Dictionary[String, String] = {
		"fountain": "fountain_burst", "windmill": "sail_whirl", "hay": "moo", "rooster": "rooster",
		"chime": "clock_chime", "tree": "leaf_fall", "hedge": "hedge_rustle",
		"lighthouse": "foghorn", "lamp": "swap_click", "hop": "fun_boing",
	}
	if not table.has(kind) or (_speed_known and _fast):
		return
	if (kind == "hay" or kind == "rooster" or kind == "chime") and not _alive_gate():
		return
	var g: float = 0.6 if not is_finite(pos.x) else _falloff(_flat_dist(pos))
	if g < 0.03:
		return
	if _clock < float(_soft_cool.get(kind, 0.0)):
		return
	_soft_cool[kind] = _clock + 0.4
	_play_shot(table[kind], g * 0.8, _rng.randf_range(0.96, 1.05))


## Remembers where the misters are. Looks again only when the path items change.
func _scan_misters() -> void:
	var world: World = _park.world
	if _mister_at < 0:
		if world.items_version == _items_seen:
			return
		_items_seen = world.items_version
		_mister_at = 0
		_mister_found.clear()
	# A slice of the path nodes at a time, so a big park never costs a frame much.
	var ids: PackedInt32Array = world.paths.ids
	var stop: int = mini(_mister_at + MISTER_SLICE, ids.size())
	while _mister_at < stop:
		var n: PathNode = world.paths.node(ids[_mister_at])
		_mister_at += 1
		if n == null:
			continue
		for edge: int in 4:
			if n.items[edge] == "queue_mister" and n.item_broken[edge] == 0:
				_mister_found.append(Vector3((float(n.tile.x) + 0.5) * TILE_M, 0.0, (float(n.tile.y) + 0.5) * TILE_M))
	if _mister_at >= ids.size():
		_misters = _mister_found.duplicate()
		_mister_at = -1


## A train's front car enters a piece with a track effect: the effect makes its sound, once for each entry.
## It uses the shot voices, so the voice limit holds. Nothing is heard at fast speed.
func _track_fx(track: TrackRide, train: int, skey: int, g: float) -> void:
	if track.segments.is_empty() or train >= track.trains.size():
		return
	var i: int = track.segment_at(track.trains[train].front)
	if i == int(_fx_seg.get(skey, -1)):
		return
	_fx_seg[skey] = i
	if g < 0.03 or i < 0 or i >= track.segments.size() or (_speed_known and _fast) or paused:
		return
	var seg: TrackSegment = track.segments[i]
	var sound: String = ""
	if seg.fx >= 1 and seg.fx < FX_SOUNDS.size():
		sound = FX_SOUNDS[seg.fx]
	elif seg.fx == TrackSegment.FX_SOUND and seg.fx_sound >= 0 and seg.fx_sound < FX_BOX_SOUNDS.size():
		sound = FX_BOX_SOUNDS[seg.fx_sound]
	if sound != "":
		if not sounds.has(sound):
			_need(sound)
		_play_shot(sound, g * 0.8, _rng.randf_range(0.97, 1.03))
