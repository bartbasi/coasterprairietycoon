# Phone frame time and memory plan

Written 2026-12-23 for the Phase 2 beta and after. The targets are from brief section 6 and nobody lowers them but Bart:

- 60 frames per second on the Fold5.
- 30 frames per second on a four year old mid-range phone.
- A park with 2,000 guests and 40 rides on a 128 x 128 tile map.
- Save and load in under 3 seconds for a park that size.

No phone has run a build since the second beta, so every number below is still to be measured.

## How to measure

With the phone plugged in, unlocked, USB debugging on, in Git Bash from the repo root:

```bash
scripts/phone_check.sh --label start                      # install, start, settle, measure the front door
scripts/phone_check.sh --measure-only --label clover_far  # measure what is on screen now
scripts/phone_check.sh --self-check                       # no phone needed
```

Each run writes `build/phone/<date-time>-<label>/` (git ignores it): `report.txt` with the frame times, memory and warnings, `frames.txt`, `meminfo-*.txt`, `logcat.txt` (this app's process only) and `screen.png`. Copy the numbers into a dated report in docs/bench/.

How to run one row of the table: open the park, set the view, then run `--measure-only` with that row's label and, during the 40 seconds, do what the "While measuring" column says. One person holds the phone, another types.

The numbers come from the game's own frame lines (every 10 s in a debug build, the most reliable), SurfaceFlinger (when each frame reached the screen: `--latency`, which Android 17 may leave empty, and the `--timestats` counters) and `dumpsys meminfo`. They include everything the phone does with the app: drawing, the simulation tick, input. They do not split the cost between the CPU and the GPU. For that, use the PC (tests/render/busy_bench.gd) and the phone's own tools.

Settings for every row: Graphics set to Auto (the default), then the two rows marked Low and High repeated with that setting. Battery above 50 percent, not charging faster than it drains, brightness at half, Do Not Disturb on, no other app open. Let the phone rest for a few minutes between rows if the battery temperature in the report rose by 30 (3 degrees) or more, because a hot phone slows itself down and the numbers then say little about the game.

## What counts as good

| Measure | Fold5 | Mid-range phone | Where it comes from |
|---|---|---|---|
| Mean frame time | 16.7 ms or less (60 fps) | 33.3 ms or less (30 fps) | brief section 6 |
| p95 frame time | 20 ms or less | 40 ms or less | a proposal: the target holds for nearly every frame |
| Frames over twice the target | under 1 percent | under 1 percent | a proposal |
| Hitches over 250 ms while playing (not loading) | none | none | a proposal |
| Total PSS memory in the settled park | under 1.2 GB | under 900 MB | a proposal: a 4 GB phone kills a foreground app near 1.5 GB |
| Memory growth over 5 minutes at 4x speed | under 10 percent | under 10 percent | a proposal: a leak check |
| Warnings and errors in the app's log | none that repeat every frame | same | a proposal |
| Battery temperature rise in one 40 s run | under 30 (3 degrees) | under 30 | a proposal |

A miss is reported with the measurement and the options. The target is not lowered.

## The rows

Park sizes are from data/scenarios: Clover Meadow 64 x 48, Brookside Commons 64 x 64, Redrock Canyon 96 x 96, Cinderpeak Caldera 128 x 128.

| Label | Park and state | View | While measuring | Why |
|---|---|---|---|---|
| `start` | Front door, nothing open | Idle | Nothing, then open Play and back | Baseline memory and frame time of the menus |
| `clover_start` | Clover Meadow, new park, 1x | Start zoom | Pan a little, rotate once | The slice. The easy case |
| `clover_far` | Same park | Zoomed all the way out | Pan | The far meshes |
| `big_start` | Cinderpeak Caldera, new park | Start zoom | Pan, rotate | The biggest land, no guests yet |
| `big_far` | Same | Zoomed all the way out | Pan | Land and the far view at 128 x 128 |
| `busy_mid` | A busy 128 x 128 park: about 40 rides, 2,000 guests | Mid zoom | Pan, rotate, zoom in and out | The brief's target park. The one that decides |
| `busy_far` | Same | Zoomed all the way out | Pan | The worst case for draw calls |
| `busy_close` | Same | Zoomed in on a coaster | Pan along the track | Close detail, many guests on screen |
| `busy_4x` | Same | Mid zoom | Game speed 4x | The simulation's share |
| `busy_night` | Same, night on | Mid zoom | Pan | Lights and shadows at night |
| `busy_ride_cam` | Same | Ride camera on a coaster | Ride one full circuit | The perspective view |
| `busy_low` and `busy_high` | Same | Mid zoom | Pan | Graphics Low and High, to see what each setting buys |
| `busy_5min` | Same | Mid zoom | Leave it 5 minutes at 4x, then measure again | Memory growth, heat |
| `weather_rain` and `weather_snow` | A park in rain or snow (Brookside, Frostline Lodge) | Mid zoom | Pan | The weather layers |
| `fireworks` | A park with a fireworks show running at night | Mid zoom | Watch the show | The particle load |

Two more checks that are not frame times:

- Start to front door and start to a playable park, cold start: `scripts/phone_check.sh --cold --label cold`. The report gives the Android start time (`TotalTime`, until the first frame of the activity, which is the boot picture). The front door comes later. On the PC the front door needs 12.8 s from launch, more than 95 percent of it spent loading and checking scripts (docs/bench/2026-12-23-trial-build.md), and a phone will be slower at that. The debug build prints `coaster: front door at N ms` and `coaster: shell ready at N ms` (src/app/main.gd), and a frame line every 10 s (src/app/frame_log.gd: mean, p95, worst, draws, guests, screen, memory). `phone_check.sh` prints these lines and sums the frame lines. Without them, time it by the screen recording or by eye with a second person.
- Save and load of the busy park: the target is under 3 seconds. Time it by the screen recording (save from the menu, then Continue).

## The busy park

The target park does not exist on the phone yet. The PC has a builder for it (tests/render/busy_bench.gd with `park=grid`) and the autopilot (tools/bot). To get it onto the phone, the lead or the QA agent saves one with SaveStore into a dev folder under a plain name such as `busy_128`, and then:

```bash
scripts/phone_check.sh --push-save <folder>/busy_128 --label busy_start
```

copies `busy_128.json` and `busy_128.meta.json` into the app's own parks folder (debug builds only, through run-as). It refuses to overwrite. This was not tried on a phone. If the park does not show up under Continue, the save folder on the phone is not `files/parks` and the script needs a fix.

## Reading the result

- Mean over target, p95 fine: the park is just heavy. Check the Low row and the PC split by layer.
- Mean fine, p95 or hitches bad: something runs in bursts (the simulation tick at 4x, a rebuild of a mesh, autosave, the sound). Look at the log and at `busy_4x` against `busy_mid`.
- Frames over 16.7 ms on the Fold5 inner screen but fine on the cover screen: fill rate. The inner screen has about 1.9 times the pixels of the cover screen (1812 x 2176 against 904 x 2316). Try a lower render scale before anything else, and report it to the lead.
- Memory grows in `busy_5min`: a leak. Report which scene it grew in.
- The same app runs at 120 Hz on the Fold5 if the game asks for it. SurfaceFlinger will show 8.3 ms steps then. A mean near 8.3 or 16.7 ms is fine. Report the refresh rate line from the report next to the result.
