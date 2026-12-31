# Architecture

This is the contract for the code. Every agent builds against it. Changes go through the lead, who edits this file and logs the reason in docs/DECISIONS.md. The game rules and numbers live in docs/DESIGN.md and docs/design/; this file says where code goes, who owns it, and how the parts talk.

Status: version 0.3. Reconciled with docs/DESIGN.md and changed after the first code review (docs/reviews/review-2026-12-07.md) on 2026-12-07. Sections 5 to 13 fix the module boundaries and the rules that keep the simulation deterministic. Class by class detail is added per module at the start of the phase that builds it: the owning engineer proposes the public classes in their first task, the lead reviews them and records them here before parallel work on that module starts.

## 1. Goals the architecture must hold

1. The simulation is separate from rendering and input. It runs headless, on a fixed tick, from a seed. Same seed and same commands give the same park (brief section 7).
2. Every ride, stall, scenery item and coaster type is a data definition plus a mesh builder. Adding one does not change the core.
3. 2,000 guests and 40 rides on a 128 by 128 map, at 60 frames per second on the Fold5 and 30 on an older mid-range phone. Save and load in under 3 seconds.
4. Agents work in parallel without editing the same files.
5. No network code, no permissions, saves that cannot run code.
6. The after 1.0 features in brief section 13 can attach without a rewrite (section 15).

## 2. Layers

```
            +------------------------------------------------+
            |  app shell (src/app, src/ui)                   |
            |  screens, HUD, panels, front door, About       |
            +-----------+--------------------+---------------+
                        | reads state        | sends commands
            +-----------v--------+  +--------v---------------+
            | render (src/render,|  | input and tools        |
            | src/models, audio) |  | (src/input, src/tools) |
            +-----------+--------+  +--------+---------------+
                        | reads state        | check() and submit()
            +-----------v--------------------v---------------+
            |  simulation (src/sim, src/sim/track)           |
            |  plain classes, fixed tick, seeded             |
            +-----------+------------------------------------+
                        | reads
            +-----------v--------+       +-------------------+
            | definitions        |       | save (src/save)   |
            | (src/defs, data/)  |       | JSON in and out   |
            +--------------------+       +-------------------+
```

The dependency rule: an arrow points from the user to the used. Nothing lower may name anything higher.

- src/sim/ and src/defs/ use only each other and Godot's core data types (int, float, String, Vector types, Array, Dictionary, packed arrays, RefCounted, RandomNumberGenerator). No Node, no scene tree, no Input, no rendering classes, no Time, OS or Engine calls, no file access, and no global random functions (`randf`, `randi`, `randf_range`, `randi_range`, `randomize`).
- The one exception to "no file access": src/defs/loaders/ reads the files in data/ with FileAccess and the JSON parser. Definition classes themselves take a parsed Dictionary and stay pure. Nothing in src/sim/ reads a file.
- The simulation runs on one thread. No `Thread`, `WorkerThreadPool`, `Mutex` or `Semaphore` in src/sim/ or src/defs/, because results would then depend on scheduling.
- A test in tests/project/ enforces the three rules above by scanning for the forbidden names. The lead writes it before the first simulation file is merged.
- Game code never names a path under `res://prototypes`, `res://tools` or `res://tests`. Those three folders and docs/ are left out of every export by the export filter, and tests/project/ checks both rules once export_presets.cfg exists.
- src/save/ uses src/sim/ and src/defs/ plus FileAccess, DirAccess and JSON.
- src/render/, src/models/ and src/audio/ read simulation state and the event buffer. They never write to the simulation.
- src/input/ and src/tools/ change the park only by calling `Park.check()` and `Park.submit()`.
- src/ui/ reads state and submits commands. It may use everything below it.

## 3. Directory map

| Path | What lives there | Owner |
|---|---|---|
| src/app/ | `AppInfo` (name, version, legal lines), `Links` (the only file that opens an address), the main scene script, the tick driver | lead |
| src/sim/core/ | `Park` (root of all state), the clock and calendar, random streams, command queue, event buffer, state hash | sim-engineer |
| src/sim/world/ | terrain, water, tile elements, the path graph, land ownership | sim-engineer |
| src/sim/guests/ | guests, needs, thoughts, choices, the guest event wheel, route fields | sim-engineer |
| src/sim/staff/ | staff, duties, patrol zones, training | sim-engineer |
| src/sim/rides/ | ride lifecycle and operation for every ride kind, stalls and facilities, breakdowns, inspections | sim-engineer |
| src/sim/park/ | finance and the ledger, loans, marketing, research, weather, park rating, awards, scenario objectives | sim-engineer |
| src/sim/designs/ | saved coaster designs: read from a ride, checked, placed as one command | sim-engineer |
| src/sim/editor/ | the scenario editor session: the draft, its commands, problems, export and test play | sim-engineer |
| src/sim/track/ | piece catalog, track layout and validation, builder logic, train physics, measurements, ratings for tracked rides, block sections | coaster-engineer |
| src/defs/ | definition classes. src/defs/loaders/ holds the only code that reads data/ | sim-engineer |
| src/save/ | save and load, validation, migrations between save formats, autosave | sim-engineer |
| data/pieces/ | track piece tables, if the coaster-engineer keeps them as data | coaster-engineer |
| data/coasters/, data/rides/, data/stalls/, data/scenery/ | one JSON definition per item | content-dev |
| data/designs/ | built-in coaster designs, same format as a player's own | coaster-engineer |
| data/shows/ | built-in fireworks shows | content-dev |
| data/scenarios/, data/balance/ | scenario files and the economy constants | game-designer |
| src/models/kit/ | the mesh building kit: sweeps, lathes, extrusions, bevels, vertex colors, shared materials | art-dev |
| src/models/rides/, src/models/stalls/, src/models/scenery/ | one mesh builder per model, and one `registry.gd` per folder that maps its model ids to its builders | content-dev (the art-dev writes the first builder in each folder, and that task's brief grants the path) |
| src/models/registry.gd | the top registry. It only lists the folder registries, so it changes when a folder is added, not when a model is | art-dev |
| src/render/ | the park view, terrain and track meshing, guest drawing, camera rig, lighting, weather effects, fireworks, ghost previews | art-dev |
| shaders/ | every `.gdshader` file | art-dev |
| src/theme/ | UI theme, colors, text sizes. src/theme/fonts/ holds the approved font and is never edited | art-dev |
| src/input/ | gesture recognizer, camera control from touch, mouse and keyboard | ux-designer |
| src/tools/ | the interactive tools (track, path, scenery, terrain, water, select) and the undo stack | ux-designer |
| src/ui/, scenes/ui/ | the app shell, HUD, build windows, info panels, management screens | ui-dev |
| src/audio/ | synthesized music and sound | audio-dev |
| tests/<area>/ | tests for each area, owned with the area | area owner |
| tests/project/ | project rules, security rules | lead |
| tests/integration/ | determinism, save round trip, whole park tests | qa-tester |
| tools/bot/, tools/soak/, tools/capture/ | autopilot bot, soak runner, screenshot capture | qa-tester |
| tools/bench/ | benchmark scene and runner | platform-dev |
| scripts/, export_presets.cfg | build, install and check scripts, export presets | platform-dev |
| prototypes/ | throwaway scenes. Never referenced from src/. Left out of every export | whoever the lead assigns |
| docs/ | documents. Holds a `.gdignore`, so Godot never imports it | see CLAUDE.md |

Phase 1 builds the real core modules inside this map (the tick core, the track module, the gesture layer, the camera rig). Only the scenes that wire them together for the three prototypes are throwaway, in prototypes/.

## 4. App shell

- scenes/main.tscn holds one node with src/app/main.gd. It instances the app scene from scenes/ui/. No autoloads are planned. If one is needed, the lead adds it.
- Screens: front door, mode screen (Campaign, Sandbox, Scenario editor, Track designer, with a Continue card), scenario list, the park screen (world view plus HUD), Info, About, Settings, Pause. The standard screens follow the playbook: the About brand block, the four About sections, license texts read from files and from the engine, the coffee button rules. The ui-dev gets those rules in its task brief.
- A screen never names its container as a type. Screens talk upward through signals. (Godot 4.7.2 can crash at quit when two scripts refer to each other as types. Forkline hit this.)
- The tick driver (`src/app/sim_runner.gd`, a Node) is the only place real time meets the simulation. Each frame it adds the frame delta to an accumulator and calls `Park.tick()` zero or more times: 20 ticks per second at 1x, 40 at 2x, 80 at 4x, none when paused. It caps the ticks run in one frame so a slow frame cannot snowball. The simulation never sees the delta.
- On `NOTIFICATION_APPLICATION_PAUSED`, focus loss, the Android back request on the front door and window close, the shell saves the park (section 11).
- `Lazy` (src/app/lazy.gd) is the one place that loads a game script by its path while the game runs, from a constant table. The front door uses it so the first frame does not wait for the whole park. The definition library loads on a thread of its own. The same thread works out the table of track pieces (`TrackCatalog.make_table()`, which reads and writes nothing shared), and the main thread puts it in use (`TrackCatalog.use_table()`) when it takes the library. Without it the first reader makes the table on the spot. The ride packs load from worker threads behind locks. tests/project allows no other file to call ResourceLoader.

## 5. Simulation core (src/sim/core/)

### 5.1 Park

`Park` is the root object. It owns every piece of state for one park and nothing else does. Two parks can exist at once (a test can run two and compare them). There are no singletons and no static state in src/sim/.

```gdscript
class_name Park
extends RefCounted

var clock: SimClock
var rng: RngStreams
var world: World
var rides: RideStore
var guests: GuestStore
var staff: StaffStore
var finance: Finance
var research: Research
var marketing: Marketing
var weather: Weather
var rating: ParkRating
var scenario: ScenarioState
var events: EventBuffer

func tick() -> void                                  # advance exactly one tick
func check(command: Dictionary) -> CommandResult     # would this command succeed, and what would it cost; changes nothing
func submit(command: Dictionary) -> void             # queue it; it is applied at the start of the next tick, or at once when the caller applies while paused
func apply_pending() -> void                         # apply queued commands without advancing time (building while paused)
func state_hash() -> String                          # SHA-256 of the canonical save form (section 11)
```

### 5.2 Time

- One tick is 1/20 second of game time at 1x. `SimClock` counts ticks as an int and derives the calendar from it. The calendar is DESIGN 6.2: 1,200 ticks to a day, 8 days to a month, 12 months to a year. The constants live in one file.
- Motion runs at real speed and the calendar is compressed (DESIGN 6.3). Code never converts one into the other: durations are in ticks or game seconds, dates come from the clock.
- Nothing in the simulation asks what time it is in the real world.

### 5.3 Tick order

Every tick runs the same steps in the same order. This is DESIGN 6.5 with the housekeeping steps added:

1. Apply the commands queued for this tick, in the order they were submitted, then recount the lit tiles if anything changed.
2. Rides, in ride id order: operation state machines, then vehicles on tracked rides (section 7).
3. Guests, in guest id order: those whose once per second update falls on this tick, and those with a movement or timer event due (section 8).
4. Staff, in staff id order, the same way, then the VIP visit if there is one.
5. Guest arrivals.
6. Economy accrual.
7. End of period processing when this tick ends a day, month or year (DESIGN 6.2 to 6.4), in the order DESIGN 6.4 gives: weather for the next day, park rating, daily charges, then the month end and year end steps.
8. A fixed count of route field rebuilds, if any are dirty (section 8.3).
9. Advance the clock.

Work that is spread over ticks is budgeted by count, never by measured time. A budget in milliseconds would make the result depend on the machine.

### 5.4 Commands

Every change the player, the bot, the tutorial or a scenario script makes to a park is a command: a Dictionary with a `type` string and plain data fields. Examples: `place_path`, `raise_land`, `place_ride`, `build_track_piece`, `remove_track_piece`, `open_ride`, `set_ride_price`, `hire_staff`, `set_patrol_zone`, `take_loan`, `set_research`, `start_campaign`, `set_speed` is not a command (speed is not park state).

- `Commands` (one file per area) has a typed constructor function per command, so callers do not build dictionaries by hand.
- Each area owns its commands in its own folder: a handler table that maps a command type to its check and apply functions. The core holds a fixed list of areas and asks each for its table at start. Track commands live in src/sim/track/ and the coaster-engineer adds one without touching src/sim/core/.
- `check()` and every other read are pure. They never create, fill, mark dirty or queue any simulation cache, and they never draw a random number. Only a tick step or an applied command may do those things. A read that needs a route field or a rating that does not exist yet gets "unknown". Otherwise how the player moves a finger would change the park.
- A submitted command waits in the queue until the next tick starts. The queue is part of the save.
- `check()` validates and returns a `CommandResult`: ok or an error code, the cost, the refund, and data for the preview. An error carries enough data for the tool to say why in words: which object blocks, on which tiles, and the heights involved (UX 4.9). Tools call it every time the ghost moves, so it must be cheap.
- A batch command holds a list of commands that succeed or fail together and count as one undo entry. Closing a circuit, joining a gap and placing a saved design are batches (UX 4.16, DESIGN 21.2).
- Applying a command returns the same result plus the inverse commands that undo it, when it can be undone. The undo stack in src/tools/ stores those. Undo is itself a list of commands, so replays and saves stay correct.
- An undo is not a purchase. `ToolHost.undo()` checks the cash once, for the sum of the whole stroke, and only when the undo costs money in all. Its steps then run with `sum_checked: true` and skip their own cash check. A forward command that carries the field is still checked.
- Every undo command returns an inverse too, so an undo that is refused half way can be put back. Optional fields on undo commands: `undo` (this is an undo), `charge` (what it costs), `refund` (a cap on what it pays back, never more than was paid), `book` (the ledger line the money came from), `items` (path items go with the piece), `links` (the exact links of a path piece). A restore is refused when its `charge` is less than taking the same thing up again would refund now, and its `day` is never later than today.
- `Finance.can_pay` is true for a negative amount, because money coming back is not a cost. It is false for zero while cash is below zero, so nothing new is built in the red (DESIGN 13).
- Every applied command is appended to a command log with its tick. The log, plus the seed and the scenario, replays the park. The determinism test, the bot and the soak test all drive the park through commands only.
- Commands are validated as untrusted input, because they can come from a replay file.
- `hint_told` (ParkArea) records that a one time hint was shown. It costs nothing and has no undo. The ids are `Park.HINTS`, the record is `Park.hints_told`, and a save holds it only when it is not empty.

### 5.5 Events

The simulation reports what happened through `EventBuffer`: a list of plain event records for the current tick (a guest thought, a breakdown, a crash, money spent at a point, an award, a research unlock, a ride opened). The shell drains it after the ticks of each frame and hands the events to the views, the audio and the HUD. The simulation does not use signals and does not know who listens. An event's kind is a string constant that its own area defines (for example `guest.thought`, `track.crash`), so no shared list has to be edited by every area.

### 5.6 Randomness

- `RngStreams` holds one seeded `RandomNumberGenerator` per subsystem (guests, arrivals, weather, breakdowns, research, staff, scenery, misc), each seeded from the park seed and a fixed stream number. A new random draw in one system then does not shift the others.
- The seed and state of every stream are saved and restored. Both are full 64-bit ints, which a JSON number cannot hold (section 11), so each is saved as a decimal string and parsed back with a check that the text is a valid int.
- Views and audio use their own generators. Those never feed back into the simulation.

### 5.7 Numbers

- Money is an int in cents. Ticks, counts, tile coordinates and heights are ints.
- Simulation logic never loops over a Dictionary. It loops over arrays in id order, or over sorted keys. A Dictionary keeps the order its keys were added in, and that order changes when a park is saved with sorted keys and loaded again (seen in 4.7.2), so a loop over one would run differently after a load. Dictionaries are fine for lookup by key.
- No float in park state is ever NaN or infinite. The physics clamps and checks its outputs, and the save writer refuses a park that holds one (section 11).
- Guest needs are ints on a fixed scale that DESIGN defines.
- Floats are allowed where physics needs them: a vehicle's position and speed along its track, and measured ride data. They are saved at full precision, so a loaded park hashes the same as the saved one.
- The determinism promise is for one build on one machine: the test, the soak and replays made on that device. A save moved to another device loads and plays correctly, but its future is not promised to match tick for tick, because trig and power functions can differ in the last bit between processors. Stored ride ratings travel with a track design, so a design shows the same ratings everywhere.

### 5.8 State hash

`Park.state_hash()` serializes the park to its canonical save dictionary, writes it as JSON with sorted keys and full precision, and returns the SHA-256 of the text. One code path serves the save file, the hash, the determinism test and the save round trip test. It is slow by design and is only called by tests and tools.

The save holds everything that can change a future tick. That includes state that is easy to forget: commands queued but not yet applied, the order of guests inside each timing wheel bucket, the queue of dirty route fields and its order, a route field still in use while its replacement is built, and how far a measuring lap spread over ticks has got. A piece of state may be left out only if it is rebuilt on load and a test proves the rebuilt value is the same. The proof for the whole rule is the continuation test (section 14): a loaded park must stay equal to the park that was never saved.

## 6. World (src/sim/world/)

- Units: one tile is 4 m by 4 m. Heights are ints in 1 m steps, 0 to 64. DESIGN 5.1 names the axes x (east), y (south) and z (up). In Godot, tile (x, y) maps to world X = 4x and Z = 4y, and design z maps to Y. Directions are 0 north (toward smaller y), 1 east, 2 south, 3 west.
- Map size is up to 128 by 128 tiles, set by the scenario.
- Terrain: a height per tile corner (129 by 129 at full size), a surface type per tile, a water level per tile, and an owned flag per tile.
- Tile elements: each tile holds a short list of elements, each with a kind, a base height, a clearance height and the id of what it belongs to (a path node, a ride, a track segment, a scenery item, a wall on an edge). Elements stack, which is how bridges, tunnels and underground building work. `World.is_clear(tile, from_height, to_height)` answers every "can I build here" question, for terrain, paths, rides and track alike.
- The path graph: every path or queue tile element is a node with an id, a position and links to its neighbors. Guests and staff move along graph edges. Nothing above the graph may assume a node is a tile center or that an edge is straight (section 15).
- The world keeps dirty marks per 16 by 16 tile chunk for each layer (terrain, water, paths, scenery). Views rebuild only dirty chunks.

## 7. Rides (src/sim/rides/ and src/sim/track/)

### 7.1 Definitions decide, kinds implement

A ride definition names one operation kind from a small fixed set that the core implements, plus parameters. The planned kinds: `flat_cycle` (load, run a cycle, unload), `continuous` (guests board and leave while it turns), `walkthrough` (maze, fun house), `show` (cinema, circus), `tower`, `slide`, `free_vehicles` (bumper cars, bumper boats, rowing and pedal boats), `tracked` (anything with vehicles on a track) and `transport` (tracked, with more than one station). A new ride is a new definition. A new kind is a core change and should be rare. DESIGN's roster assigns a kind to every ride.

The sim-engineer owns the ride lifecycle for every kind: build, test, open, close, queue, load and unload guests, price, income, age, reliability, breakdowns, inspections. A `Ride` holds its definition id, its tiles, entrance and exit, state, statistics and queue.

### 7.2 The track module boundary

The coaster-engineer owns everything about track and vehicles, behind one interface that the ride lifecycle calls:

```gdscript
class_name TrackRide            # in src/sim/track/, one per tracked ride
func step() -> void             # advance all vehicles one tick
func can_dispatch(station: int) -> bool
func dispatch(station: int) -> void
func vehicles_in_station(station: int) -> Array[int]
func is_circuit_complete() -> bool
func start_test() -> void       # runs a measuring lap
var measurements: RideMeasurements   # top speed, g forces, airtime, drops, inversions, length, duration
var ratings: RideRatings             # excitement, intensity, nausea and the reasons
var hazard: int                      # none, stalled, rolled back, crashed
```

Inside the module:

- A track is a chain of segments. Each segment has an entry and exit frame (position, direction, slope, bank), a center line spline, a length, a clearance volume and flags (lift, launch, brake, block brake, station, photo). The piece catalog generates segments from grid pieces. Physics, measurement, rendering and the ride camera read segments only and never ask which grid piece made them.
- Builder logic with no UI: the set of pieces that may follow the current end, the next piece toward a target direction, slope and bank (UX 4.4), the ghost segment, build, remove last, change a built piece's modifier or speed, and a route search that closes the circuit or joins a gap within a fixed piece limit and a fixed search budget counted in steps (UX 4.16). It validates through `World.is_clear()` and runs as commands.
- Vehicles: a train's state is its segment index, distance along the segment, and speed. Propulsion modes cover the whole roster: gravity with lifts, launches and brakes (coasters, flume, splash boats), powered at a set speed (car ride, dark ride, monorail, railway), water current (rapids), and a cable (chairlift).
- Integration: each tick is split into fixed substeps. The starting count is 10, so 200 steps per second of game time, because DESIGN 10.4 needs g values that hold through a 10 m loop at 40 m/s. Measured g is averaged over a 0.25 s window (RATINGS 2). The coaster-engineer confirms or changes the count in Phase 1 and records why.
- Ratings use only add, subtract, multiply, divide, min and max (RATINGS 1), so a rating computed from the same measurements is the same on every device.
- Block sections: a train may not enter a block that is occupied.
- A full measuring lap for the test run can also be computed ahead of time, spread over ticks by a fixed step count per tick, so ratings appear quickly without waiting for a real lap.

## 8. Guests (src/sim/guests/)

### 8.1 Two clocks per guest

A guest does nothing on most ticks.

- Logic, once every BEAT game seconds (2 since 2026-12-25). Each guest runs its needs, happiness, chance rolls and decisions on the tick where the tick number mod UPDATE_TICKS (40) equals its id mod UPDATE_TICKS (DESIGN 6.5), and the update counts BEAT seconds. That is 50 guests per tick at 2,000 guests, spread evenly. "Chance p per second" in DESIGN means one draw of BEAT times p in this update.
- Movement, by segment. A guest's position is a segment: from point A at tick t0 to point B at tick t1. The simulation stores the segment and does no movement work between its ends. A timing wheel (an array of buckets indexed by tick) wakes the guest when the segment ends, when a timer runs out, or when a ride unloads it. The view interpolates along the segment, on the processor or in the vertex shader. DESIGN 6.5 says movement updates every tick; the segment gives the same positions on every tick without the per tick work, and the designer has been asked to word it that way.
- This update must stay cheap, because at 4x it runs 4,000 times per real second at 2,000 guests. Anything it reads about the guest's surroundings (litter and vomit within 2 tiles, guests in the 3 by 3 tiles around, scenery value within 2 tiles, lamp and entertainer cover) comes from per tile counters that the world keeps up to date when things change. The update never scans tiles or other guests.
- This replaces the brief's "guests far from the camera may update less often". Every guest gets the same treatment wherever the camera is, so the camera never affects the simulation. DESIGN 6.6 makes the same call.
- Guests are processed in id order and wheel buckets in insertion order, so the order is the same on every run.

### 8.2 Guest data

One `Guest` object per guest with typed fields. DESIGN 7.1 lists every field and its range, and all of them exist from Phase 2 so saves do not change shape when groups and VIPs arrive in Phase 5. Guest ids are never reused. Needs are ints in thousandths (DESIGN 7.5).

### 8.3 Routes

- Each destination a guest can head for (a ride entrance, a stall, a facility, the park exit) has a route field: for every path node, the walking distance in path tiles to that destination (DESIGN 7.21). A guest steps to the neighbor with the smaller distance, and the same field answers the "how far is it" question in ride and stall choice (DESIGN 7.8). There is no search per guest.
- A path edit marks the affected fields dirty. Dirty fields are rebuilt by breadth first search from the destination, a fixed number per tick in a fixed order (section 5.3, step 8). A guest whose field is being rebuilt uses the old field until the new one is ready.
- Fields are built on first need, so a destination nobody heads for costs nothing. "Need" means a guest or staff member choosing that destination during its own update in a tick. A tool preview or a panel never causes a field to be built (section 5.4).
- Getting lost, wandering and map use are rules in DESIGN, built on top of the field lookup and a seeded random walk.
- Memory: at most a few thousand path nodes and about a hundred destinations, stored as packed int arrays.

### 8.4 Staff

Staff use the same wheel and the same path graph. Their duties, zones and training are in DESIGN.

## 9. Definitions (src/defs/, data/)

- Each item is one JSON file with a stable string `id`. Saves store ids, never array positions, so content can be added in any order without breaking saves.
- Definition classes: `CoasterTypeDef`, `RideDef`, `StallDef`, `ItemDef` (what guests buy and carry), `FacilityDef`, `SceneryDef`, `ThemeDef`, `StaffDef`, `ResearchDef`, `ScenarioDef`. Each has a loader in src/defs/loaders/ that validates every field and reports the file and field on failure. A test loads every file in data/. Data folders for items, facilities, staff, research and themes are named and given owners in CLAUDE.md before Phase 2 starts.
- The data ships as plain files (export include filter), read with FileAccess and the JSON parser. The game never calls `load()` on data.
- A definition names its model by a string id and passes parameters to it. `ModelRegistry` (src/models/registry.gd) finds a builder script by model id. It lists one registry file per model folder, and each folder registry maps its ids to builders through `preload` constants. Adding a model is one builder file and one line in that folder's registry, both owned by the same agent.
- The rides of docs/design/RIDES_80.md come in packs: `src/models/rides/pack_<letter>.gd` maps model ids to builders, one file `new_<id>.gd` per ride. `Lazy` loads a pack when one of its rides is first needed.

### 9.1 The mesh builder contract

```gdscript
# Every builder script has this one static function.
static func build(params: Dictionary, style: ModelStyle) -> ModelResult
```

`ModelResult` holds: the static mesh; the moving parts, each with a pivot and a named animator from a small standard set (spin, swing, bob, lift, slide) and its parameters; seat anchors where riding guests are drawn; light points for night; and the triangle count. The renderer drives the animators from the ride's simulation state (cycle phase, speed). A model therefore animates without ride specific code in the renderer. `ModelStyle` carries the approved art direction (palette, bevel size, material set), so builders do not hard code colors.

Models use vertex colors and a few shared materials, not textures, to keep draw calls low.

## 10. Rendering (src/render/)

- `ParkView` (Node3D) owns one sub view per layer: terrain, water, paths, scenery, track, rides, guests, staff, effects, ghost previews, lighting, camera rig.
- Terrain, paths and scenery are meshed per 16 by 16 tile chunk and rebuilt only when the world marks the chunk dirty. Small repeated scenery uses one MultiMesh per item type per chunk.
- Track: rails, ties and supports are swept along segment splines, one mesh per segment, rebuilt when the segment changes.
- Station buildings: src/models/trains/station_styles.gd gives a track look its own building (log cabin, garage and so on). A look with no style keeps the striped hall. A style draws in the look's colors, so a painted ride repaints its station too.
- `ModelCache` builds each model once per id and parameters and keeps it for the session, at most 300 of them.
- Guests and staff: MultiMesh, with per instance color. Positions come from the guest segments (section 8.1). The crowd prototype in Phase 1 measures processor side interpolation against shader side and picks one.
- Vehicles are drawn between ticks by interpolating with the fraction of a tick that has passed. That fraction lives in the view only.
- Camera rig: an orthographic camera at a fixed pitch, yaw in four 90 degree steps with a turn animation, zoom by changing the orthographic size, and a follow target for the build point. The ride camera is a second, perspective camera placed from the vehicle's position on the segment spline. The reduce motion setting softens it (DESIGN).
- Day and night, park lights, weather effects and fireworks are view features fed by simulation state and events.
- Views get the event buffer after each frame's ticks. They keep no state the simulation needs.

## 11. Saves (src/save/)

- Files, all in the app's own storage (`user://`): `parks/<slot>.json` (saved parks and autosaves), `designs/<name>.json` (track designs), `scenarios/<name>.json` (player made scenarios), `progress.json` (campaign unlocks), `settings.json`. No import, export or sharing.
- A park save is one JSON document: `format` (an int), the app version, the scenario id, the seed, the tick, the random stream states, the command queue, then one object per subsystem. Large int arrays (terrain) are run length encoded.
- Each module writes and reads its own state through `to_dict()` and `from_dict()` in its own folder. src/save/ calls them, checks the envelope, and handles files, formats and migrations. The track module's state in a save belongs to the coaster-engineer. One `format` number covers the whole file, and the lead raises it when any module's shape changes.
- Reading: the JSON parser only. Every field is checked for type, range and shape. A bad field falls back to a safe default or the load is refused with a message; it never crashes and never creates an object from file data.
- Every JSON number comes back from Godot's parser as a float. A loader never tests for an int type. For an int field it checks that the value is a finite whole number inside the field's range and then casts it. Ints that may pass 2^53 (the random stream seeds and states) are saved as decimal strings.
- The writer refuses a park that holds a NaN or infinite float, and reports it as a bug. The loader treats a null or out of range number as a bad field.
- Sizes: the loader checks the file size before reading it, and checks the length of every array and string against a far ceiling before using it. Numbers have a far ceiling too. A ceiling is never a limit a real player can reach.
- A save with a `format` newer than the app knows is refused with a plain message and left untouched. A definition id the app does not have removes that one object safely (a ride is refunded, a scenery item is dropped) and the player is told what was removed.
- Writing: to a temp file, then rename over the old one. The previous autosave is kept as a backup. A failed rename is handled. The sim-engineer tests in Phase 1 whether renaming onto an existing file is a single step on Windows and Android in 4.7.2, and writes the sequence to match.
- Every file src/save/ writes should go through `SaveStore.write_text_file()`. It compares the size on disk with the bytes sent before any rename, so a full phone cannot replace a good file with a short one. A cut off main file is never moved onto the backup.
- `SaveJob` (src/save/save_job.gd) finishes an autosave on a worker thread from a finished deep copy. A save on pause, on leaving or on quitting waits for it, then writes the newest park itself.
- Recovery: load tries the main file, then the backup. A leftover temp file is never trusted and is deleted. If neither loads, the player is told and nothing is overwritten until they start a new park.
- Formats: each change to the save shape raises `format` and adds a migration function that upgrades the parsed dictionary from the old format to the next. A sample save of every old format is kept in tests/save/fixtures/ forever, and a test loads each one.
- Autosave: when DESIGN 21.1 says (month end, after 20 build actions, three rotating slots), on every app pause and focus loss, and before leaving the park screen. The save dictionary is built in one go between ticks on the main thread. The simulation never ticks while a snapshot is being built, so a save always holds one tick. Phase 1 measures the build at 2,000 guests. If turning the dictionary into text is too slow for a pause save, that step alone moves to a worker thread, which gets a finished deep copy and never touches live state.
- Track designs store the segments, the coaster type id, the measured data and the ratings. Loading one validates it like any other untrusted file and checks it against the park's unlocked content.

## 12. Input and tools (src/input/, src/tools/)

- `GestureRecognizer` turns touch, mouse and keyboard into the same gestures: tap, long press, one finger drag, pinch, two finger twist, wheel, key actions. Input map entries are added by the lead.
- A gesture goes to the open panel if it started on one, else to the active tool, else to the camera.
- Each tool (track, path, queue, scenery, terrain, water, select) keeps only its own interaction state. It previews by calling `Park.check()` and drawing a ghost through the render layer's ghost view. It commits by `Park.submit()`. Tools hold no park state.
- The undo stack stores the inverse commands returned by applied commands. It belongs to the session and is not saved.
- Close circuit: `TrackCloser` (src/sim/track/track_closer.gd) searches a slice at a time, so the track tool gives it a share of each frame. Its budgets count nodes, never time, so the same track gives the same route.
- The build windows are panels in src/ui/ that drive the tools through a small interface each tool publishes. docs/design/UX.md defines the layouts and sizes.
- Godot 4.7 cannot read a foldable's hinge position or fold posture without a plugin, and plugins are not allowed. Layouts keep a band clear of controls by screen shape instead (UX 2.6). Folding or unfolding changes the window size, and every screen must relayout without losing tool state.

## 13. UI, audio, links

- UI panels refresh from simulation state a few times per second, or when an event says something changed, not every frame.
- Layout follows window size. Three reference shapes: the Fold5 inner screen (2176 by 1812), a landscape phone (2340 by 1080), a resizable Windows window. Sizes are in dp. Text scaling is a setting.
- Audio is synthesized into streams at load, then mixed by events and by what is near the camera. Music and effects have separate volumes.
- `Links` in src/app/links.gd is the only file that calls `OS.shell_open`, and only with its own constants. A test enforces it.

## 14. Verification hooks

| Check (brief section 11) | Where | How it uses the architecture |
|---|---|---|
| Unit tests | tests/<area>/ | Simulation classes are plain objects, so tests build a small `Park` and tick it |
| Determinism | tests/integration/ | Two parks, same seed and command script, 1 game year of ticks, equal `state_hash()` |
| Save round trip | tests/save/, tests/integration/ | Hash, save, load, hash again. Load every fixture of every old format |
| Save continuation | tests/integration/ | Run park A, save it, load the file as park B, run both on with the same commands, equal `state_hash()` at the end. This catches state that the hash right after load cannot |
| Physics reference layouts | tests/track/ | `TrackRide` runs with no world and no renderer |
| Autopilot bot | tools/bot/ | Plays through commands only, from a script file |
| Soak, 10 game years | tools/soak/ | Bot park at uncapped tick rate, headless. Checks the ledger sum, stuck guests, negative counts, script errors, memory |
| Benchmark | tools/bench/ | A fixed park with 2,000 guests and 40 rides, a fixed camera path, frame times written to a report |
| Capture | tools/capture/ | Builds each model from its definition and saves screenshots at three zooms and four rotations |
| Photo studio | tools/capture/studio.sh | One windowed start serves many callers and makes a sheet per ride or design: four turns, near, far, running, night. See tools/capture/STUDIO.md |
| Test clerk | scripts/batch.js, scripts/cpu.sh | Runs up to ten waiting test files in one engine start. The last output of each file is kept in %TEMP%/coaster_batch/last |
| Start and quit | tests/app/ | The app starts, and quitting at once or with a park open keeps the save |
| Privacy audit | tests/project/, scripts/check_apk.sh | Forbidden class scan, single link file, manifest with no permissions |

The ledger invariant: `Finance` records every money movement as a ledger entry in one of the categories in DESIGN 13.2. Cash on hand is never set directly. The ledger keeps a total per category per month for the whole life of the park, and the individual entries only for the current and previous month, so ten game years do not grow memory. A check at every month end, and the soak test every game day, assert that cash equals the sum of every category total.

## 15. After 1.0 attach points

Nothing here is built for 1.0. These notes say what must stay true so each can be added later.

- Water park. Pools are a new tile element kind and a new ride operation kind for a free roaming area. Slides are tracked rides with a body vehicle and the gravity propulsion mode. Changing rooms are a facility definition that sets a flag on the guest. Needs: the element kinds and operation kinds stay open lists, and guests carry a small set of named flags.
- Animal enclosures and safari rides. An enclosure is a fenced region element with an animal definition registry and a keeper as a new staff definition. A safari ride is a powered tracked ride whose ratings use the same "what is near this segment" query that scenery bonuses use. Needs: staff types come from definitions, and the nearby appeal query takes any element kind.
- Freeform spline track and curved paths. Track is already a chain of segments with their own splines and clearance volumes (section 7.2). A freeform builder is a second generator of segments. Paths are already a graph with positions (section 6). Needs: nothing outside the builder logic assumes a segment came from a grid piece, and guests move along graph edges, not from tile to tile.
- More scenario packs and scenery themes. Both are data: files in data/scenarios/ and theme definitions with their scenery items and builders.

## 16. Performance budgets (starting values, revised after the first prototypes)

| Budget | Fold5 target | Notes |
|---|---|---|
| Frame time | 16.6 ms | 33 ms on the mid-range target |
| Simulation per frame at 1x | 2 ms average, 5 ms worst | At 4x up to four times the ticks; the driver caps ticks per frame |
| Guest events per tick | about 30 at 2,000 guests | From 4 m tiles at walking speed |
| Draw calls in view | 300 | Chunked meshes, shared materials, MultiMesh |
| Triangles in view at far zoom | 400,000 | Guest far model about 40 triangles |
| Park save, 2,000 guests | under 3 s to save, under 3 s to load | About 1 to 2 MB of JSON |
| Memory on the phone | 600 MB | Measured in the benchmark |
| Dev machine | inside 12 GB RAM, 4 GB video memory | Editor plus tests |

## 17. Open technical questions

These are settled by measurement in Phase 1, not by Bart:

1. Mobile renderer cost of shadows and outlines in the chosen art direction on the mid-range target.
2. Guest interpolation on the processor or in the vertex shader.
3. Whether the pause save needs a worker thread.
4. Train substep count against physics test accuracy.
5. Whether `JSON.stringify` with full precision round trips every float exactly in 4.7.2. If not, floats in saves are stored as their bit pattern in a hex string.
6. Whether `DirAccess.rename` onto an existing file is one step on Windows and on Android.
