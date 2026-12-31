# The photo studio

One Godot start serves many requests. Built because twelve builders need
pictures of their rides again and again, and each start waits in line for the
graphics card.

## How to call it

From the repo root, in the Bash tool:

```
bash tools/capture/studio.sh <out folder> <ride id> [more ids] [--single]
bash tools/capture/studio.sh <out folder> design:<design id>
bash tools/capture/studio.sh --contact <out.png> <ride id> [more ids]
```

Give it a generous tool time limit (up to 600 seconds). It prints each answer
as it arrives. Exit code 0: all fine. 1: an item failed or had script errors.
75: gave up waiting (50 minutes) for the graphics card.

Per ride it writes `<out folder>/<id>.png`, one sheet of 12 pictures, four to
a row, 2400 pixels wide. With `--single` it also writes every picture alone as
`<out folder>/<id>_<tag>.png` at full size. Coasters (`design:<id>`) write
`design_<id>.png` and tags `day`, `day_turn2`, `hill`, `curve`, `train`,
`station`, `night`, `night_train`.

### The twelve pictures of a flat ride

| Row | Pictures |
|---|---|
| 1 | day, turns 0 to 3, play zoom |
| 2 | near (twice the play zoom, at most 96), far (zoom 6, the farthest), the run at 25 percent, the run at 50 percent |
| 3 | the wildest moment of the run, night turns 0 and 2, night near |

Single tags: `day_turn0` to `day_turn3`, `near`, `far`, `run25`, `run50`,
`wild`, `night_turn0`, `night_turn2`, `night_near`.

- Day is bright midday, night is full night, both with the park's normal
  lighting on plain grass. No money text, no birds, no weather.
- Play zoom is 48 dp per tile edge at 2 pixels per dp (what a phone shows). The
  picture is sized so the ride, with everything it reaches over a run, fills
  about two thirds of it. A tall or wide ride (the 112 m needle) cannot do that
  in a picture of at most 2000 x 1600, so the zoom drops until it fits. The
  sheet says the zoom of each picture. A small ride gets at least 640 x 480.
- The ride is centered by its own bounds, height included.
- Riders sit in the seats and six guests stand on a path beside the ride.
- "The wildest moment" is the point of the run where the moving parts (swing,
  bob, lift, drop, launch, tilt, loop) are farthest from rest. Rides that only
  spin get 75 percent.
- Night pictures show the ride running at its wildest moment.

### Contact sheet

`--contact <out.png> <ids>`: for every ride a day and a night picture side by
side (the ride running at 50 percent), the id under it, three rides to a row,
at most 2400 pixels wide.

## How it shares the graphics card

- The caller writes a request file in `%TEMP%/coaster_studio/req`, then
  waits in a line of its own (`%TEMP%/coaster_studio/line`, made with
  scripts/line.sh) for a place of its own (`%TEMP%/coaster_gpu_studio`). Only
  studio callers are in that line, so one start serves them all. `scripts/gpu.sh`
  with `GPU_ALONE=1` waits for the studio place too, so a speed measurement
  still has the machine alone.
- Before it takes the place, the caller checks that Windows can still hand out
  1.8 GB (the same test as `roomy()` in scripts/gpu.sh, and the same note file),
  because the studio runs next to other graphics runs.
- The caller that gets the place starts `studio.gd`. The studio serves every
  request that waits, oldest first, and takes new ones that arrive meanwhile,
  until 240 seconds have passed or 12 items are done. Then it leaves, the
  caller gives the place back, and the next in line takes over. Callers whose
  items were done by someone else leave the line at once.
- Answers are files: `ans/<request>/<item>.res`, and `done` last. Pictures are
  written to a temp name and renamed. A request whose caller stopped touching
  its request file for 30 seconds is thrown away. Callers delete everything
  that is theirs when they end.
- A script error while a ride is drawn is attributed to that ride and printed
  in its answer (`ERROR`, with file and line). The other rides are not
  affected. If the engine itself crashes or hangs on a ride, the next start
  finds a marker, answers that ride as crashed and does not try it again.
- If a file of the ride changed after the studio started (`data/rides/<id>.json`,
  `src/models/rides/new_<id>.gd`, or for a design its json and its coaster
  type), the studio does not draw an old version. It leaves the item alone, ends
  its run, and the next start (the same caller, back in line) draws it.
  Changes to shared files (kit, render, packs, registry, dress, paint, extras)
  cannot be avoided in a run that already loaded them: the answer names them.
- If the studio cannot start twice in a row (a script of the game does not
  compile), the caller gets the log lines in the answer of every item.

## Known limits

- A parse error in any `new_*.gd` breaks the pack that preloads it, and with
  it RideModels and so the whole game, not only that ride. The studio then
  cannot start and says so in the answer. To confine such an error to one
  ride, the packs would have to load their builders when needed (`load()` in
  `build()`) instead of `preload()` at the top.
- The first picture takes the engine start, the data load and the first model
  build. Later rides cost much less. See "Measured" below.
- Needs a window and the same graphics card as everything else here.

## Measured

On the dev machine while other agents ran Godot at the same time (2026-12-24):

| What | Seconds |
|---|---|
| Godot start to the studio being ready (engine, all definitions loaded) | 5.3 to 6.0 |
| Godot start to the first picture | 6.9 to 8.0 |
| A small flat ride, sheet of 12 (kraken_tubs, gyro_rings) | 2.9 to 5.2 |
| A tall ride (snap_jaws) | 9 to 10 |
| A big, detailed ride (firebird, picture 1877 x 1600) | 14 to 15 |
| A coaster design, sheet of 8 | 8.8 to 8.9 |
| One ride of a contact sheet | 0.9 to 2.8 |
| Three rides (kraken_tubs, snap_jaws, firebird) from the first Godot start to the last file | about 35 |

The wait in line is not in these numbers. It was 5 to 30 minutes and more on the
same day, while the studio still shared one line with every other graphics run.
Since it has its own line the wait should be about one start. The
studio pays it once per start and not once per ride.

The studio keeps a line per answered item in `%TEMP%/coaster_studio/stats.log`:
unix time, id, ok or error, seconds for the item, seconds from the start to
the first picture.

## Tests of the studio itself

- `selftest_error`: a script error is thrown while the item is drawn. The answer
  is ERROR with the file and line, and the other items of the request are drawn.
- `selftest_stale`: shows the changed-file rule. Put the word `fresh` into
  `%TEMP%/coaster_studio/probe.txt` first. The first start changes the file while
  it draws and leaves the item for the next start, which answers it.
- `STUDIO_ROOT=<folder>` keeps a run apart from the shared folder (used to test
  a start that fails, with a fake `godot` first in the PATH).
- `selftest_crash`: the process kills itself at once, like an engine crash, with
  no clean up. The next start finds `busy.txt`, answers that item with ERROR
  ("the studio stopped while drawing it") and goes on with the others.

## Idle picture

`--idle` with a ride sheet adds `<id>_idle.png`: the ride open and waiting,
with nobody on it, two pictures one second of game time apart at the play
zoom. Parts that idle ease in over 1.5 s, so the clock runs 3 s first. If no
part of the ride idles, the answer says so. Flat rides only.

## Boats

A boat hire ride (`boats_max` above 0) gets a lake of 10 x 8 tiles in front of
its dock, so the game accepts it. The gallery uses the same stage.

## The gallery

`bash tools/capture/gallery.sh [out folder]` (default `%TEMP%/coaster_gallery`)
draws every ride for the owner:

- `gallery_day_01.png`, `gallery_day_02.png` and so on: contact sheets of 12
  rides, by day. `gallery_night_NN.png` is the same rides by night.
- The player's names and the build price under each picture, cheapest first.
  A coaster is its first ready-made design (by id) and costs what that design
  costs.
- `gallery_report.txt`: every ride in order, with its id, price and state.
- A ride that does not build gets a red cell with the reason, and the rest are
  still drawn. Coaster types with no ready-made design are listed as not shown.

It goes through the studio like everything else, as a request of mode gallery.
Sheets that builders asked for are served first. It does not wait for changed
files: it draws what the start loaded. One start does about 12 flat rides'
worth, so a full gallery takes several starts. Give it a long time limit or run
it in the background.

A gallery waits while any ride sheet waits, so a busy hour can hold it back. A
start serves 48 gallery rides (a quarter of an item each), so the whole list of
about 120 takes three starts. Measured on 2026-12-24: 116 rides in about 20
minutes while others used the studio.

## Memory

Measured on 2026-12-24 with `STUDIO_MEMDIAG=1` (the studio then asks Windows for
its private bytes after every item, which costs a second each; the log line
`STUDIO mem after <ride>: ...` is always printed).

- A start is about 130 MB when the engine is ready and about 1.1 GB after the
  first picture. That jump is the graphics driver, not game data: the engine
  itself holds 410 to 460 MB (static) and 100 to 300 MB of video memory.
- The first version grew from 1.6 to 2.1 GB in 8 rides in steps of about
  250 MB. The steps came with every new size of the 3D viewport: the driver kept
  a new set of buffers for each size. Now the viewport only grows, in steps of
  320 x 240, and a picture is the middle of it. The camera looks at the middle
  at the same pixels per meter, so the picture is the same.
- The game keeps every model it built for the whole session. The studio
  empties those stores (`ModelCache.clear_shared()`, `RideView.clear_merged()`) when static
  plus video memory passes 800 MB, and ends the start for a new process when
  it stays above 1100 MB. A start serves at most 12 sheets or 48 gallery rides.
- The numbers Windows shows as private memory stay above 1 GB for any
  picture-taking Godot run on this machine. See the report of 2026-12-24 for the
  bare engine figure.
- Working set (what is really in RAM) was 300 to 970 MB while private bytes
  were 1.9 to 2.3 GB.

## When the studio itself is broken

If studio.gd does not parse, every order fails twice and the answer says "the
studio script itself does not load: <first parse error>", not a ride error.
Check a change to studio.gd on a copy with a .gd ending (`--check-only` does not
look at a file called studio.gd.new), and put it in place with mv.

## Seat picks for the ride camera

On a flat ride the ride camera takes its seat for each choice from
src/render/seat_picks.gd, so a phone does no ray casting when a ride starts.
The tool tests/render/seat_views.gd (picks=1) works the table out: it looks
from every seat at seven moments of the run, straight and turned or tipped a
little, with the camera's own tilt, and takes the seat and look whose worst
moments are the most open and that show the ride (its own car, arms,
neighbours, middle) in 6 of 7 moments, low in the picture or at its sides.
Wheels and towers whose riders look out over the park (LOOK_OUT in the tool)
keep their rows; look_out=1 picks them too. Run it again after a flat ride's seats or motion
change, for that ride or for all of them (about fifteen minutes headless):
`bash tools/capture/seat_picks/picks.sh [ride id ...]`. It writes the table
with `node tools/capture/seat_picks/gen_picks.js` and keeps the rows of rides
it did not run. tests/render/test_ride_camera_near.gd fails when a flat ride
has no row or its row has the wrong seat count.
