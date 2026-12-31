# Start time, 2026-12-23

Goal from the lead: the front door in the exported exe in a third of today's time, and no pause over 100 ms when Play is tapped.

Status: Stage A is built, measured and applied to the live tree. Stage B (the shell) is not started and is needed for the second goal. All numbers come from a busy PC (10 to 14 other Godot runs waiting or running), so read them as upper bounds and as ratios.

## Where the time goes

Godot's own startup is 0.25 s. More than 95 percent of the start is loading and checking scripts before the first frame. A script that names another class (a typed variable, a parameter, a static call) makes Godot load and check that class too, and so on down the chain. `tools/bench/name_graph.js` builds that name graph of src/ (304 scripts, 102,000 lines):

- `main.gd` named `UiAppShell`, and everything reachable from it is 303 of 304 scripts, 102,203 lines. All of it loaded before the first frame.
- The front door alone reached 95 scripts, 38,700 lines. One edge caused it: `UiIcons` named `UiShowIcons` (for icons it does not know), which names `UiShowWords`, which names `Park`, so a button icon pulled in the sim. With that edge cut the front door reaches 15 scripts, 2,800 lines.
- The scripts do not cost time in parsing alone: a plain copy of the 12-16 exe starts in 4 s, today's in 7.6 to 15 s (median 9.6 s headless), because the game doubled in size.

## Stage A (applied)

- `src/app/lazy.gd`: the one file that loads a game script by path while the game runs. A constant table of keys and `res://src/...gd` paths, nothing else. `tests/project/test_security_rules.gd` exempts that one file and has a new test that checks the table holds only constant `res://src/` `.gd` paths, that every load in the file takes its path from the table, and that every `Lazy.script(&"key")` call in the game names a key in the table.
- `src/app/main.gd`: builds the real `UiFrontDoor` at once, asks for the shell on worker threads, and when it has loaded adds the shell and frees the boot door. A button tapped meanwhile shows "Just a moment..." and is carried out after the handover. It names only `UiTheme`, `UiScale`, `UiFrontDoor`, `Lazy`, `FrameLog`.
- `src/ui/ui_icons.gd`: the two lines that named `UiShowIcons` now use `Lazy.script(&"show_icons")`.
- `src/app/frame_log.gd`: debug builds only, one line every 10 s with the mean, p95 and worst frame, draw calls, guests, screen name and memory. `src/render/frame_log.gd` (the old 5 s log) and its lines in `park_view.gd` are removed.
- Timing lines in the log: `coaster: front door at N ms`, `coaster: shell ready at N ms`, `coaster: frames ...`.

### Measured (exported debug exe, busy PC)

Windowed, same conditions, side by side, `tools/bench/win_drive.sh` with `LOG_FILE`:

| | Baseline (today's wip exe) | Stage A |
|---|---|---|
| Front door on screen | 15.5 s after launch | about 4 s after launch (`coaster: front door at 3977 ms`) |
| Shell ready (menus usable) | 15.5 s (the same moment) | `coaster: shell ready at 18662 ms` |
| Tap on Play at 3 s | no answer until 15.5 s | carried out at handover, no flicker, one step from door to mode screen |

Front door in 26 percent of the baseline time: the goal of a third is met. Frames (the log line every 10 s): while the shell compiled behind the door, the first 10 s window had mean 17.1 ms, p95 24 ms, worst 176 ms (the boot itself). The window that held the handover had mean 16.7 ms, p95 26 ms, worst 58 ms. After it: mean 16.7 ms, p95 23 to 26 ms, worst 28 to 32 ms. So the main thread stays near 60 fps while the shell compiles on worker threads.

Headless, interleaved (`tools/bench/start_exe.sh`, wall time of the process, front door marker for Stage A, 2 or 3 runs each, the run was cut short because the machine queue made it too slow):

| Exe | Wall time (s) | Front door marker |
|---|---|---|
| Dec 16 exe | 4.1, 3.9, 6.0 | none |
| Baseline, script mode 2 (compressed tokens, today) | 9.6, 14.9, 7.6 | none |
| Baseline, script mode 1 (plain tokens) | 10.5, 9.3, 29.3 | none |
| Stage A, mode 2 | 10.5, 9.9 | 0.94 s, 0.59 s |
| Stage A, mode 1 | 9.4, 10.6 | 1.05 s, 0.63 s |

Script export mode 1 is no faster than mode 2 and the exe is 8 MB bigger: keep mode 2. Stage A's process wall time is unchanged (it waits for the background load at exit): the total load did not shrink, it moved behind the front door.

## Stage B: what it really takes (corrected 2026-12-23, evening)

The first estimate here said 22 edges, all in the shell. That was wrong: it was the cut between the shell and Park only for the shell's own names. A full cut of the menus from the park (checked with `node tools/bench/name_graph.js . x mincut <sources> <sinks>`) is larger and reaches into other areas.

What the menus need at once: the front door, the mode screen, the saved park list, the scenario library (DefLoader), the campaign book and the settings. What the park side is: Park, UiParkScreen, the editor, the designer, the tutorial, the audio director and everything they name. Keeping the menus typed and cutting only the park side takes **24 edges**:

- 14 in `ui_app_shell.gd`: AudioDirector, UiParkScreen, UiEditorWork, Tutorial, UiDesignerPage, UiScenarioList, ScenarioStore, Park, UiEditorStart, ScenarioEditor, UiKeptCard, DesignStore, UiSettingsPanel and TrackDesign. Every one is used in the lost-park code (new_park, continue_from, _begin_*, _drop_replaced), which the reviewer is checking now.
- `defs/def_loader.gd`: `_check_scenario` calls Objectives, StartingPark and VipVisit while the library loads, and `TrackDesign.from_dict` checks the built-in designs. Those classes reach Park. So the library cannot load without the park chain unless that checking moves out of `load_all` and runs once the park chain is in.
- `defs/def_library.gd` (designs typed as TrackDesign), `save/save_store.gd` (Park and ScenarioState in 15 signatures and bodies), `tools/tutorial_record.gd` (Tutorial), `ui/ui_settings.gd` (AudioDirector), `ui/ui_map_picture.gd` (UiMapArt, which names StartingPark).

Keeping any one of the 24 edges leaves 108 of 303 scripts (38,000 lines) in the menus, so it is all or nothing. With all 24 cut the menus reach about 41 scripts and 6,700 lines, against 303 and 102,000 today. The gain is real (menus about 15 times lighter), but the change is about 120 edited sites in 14 files of 5 areas, it turns typed access to Park and the park screen into calls by name, and it changes when scenario data is checked.

### What was measured and did not work

Windowed and headless, busy PC, interleaved (shell ready, ms; the machine was very busy, so only the order matters):

| Variant | Shell ready |
|---|---|
| Stage A as applied | 9.3 s, 10.9 s, 22.4 s (the PC got busier) |
| Stage A plus a prefetch of the 7 largest modules on their own threads | 13.6 s against 9.3 s |
| Stage A plus a prefetch of all 303 scripts, leaf first | 29.0 s against 22.4 s |

More threads make it slower or no faster. The park side is one large dependency cycle (Park, Finance, the views and the screen name each other), and Godot loads a cycle in one thread. Prefetching helps nothing and costs front-door time.

Script cost by folder (source run, summed own load time, ms): ui 13,800, sim/park 12,200 (the cycle), models/rides 7,900, render 4,900, models/stalls 3,400, models/scenery 3,200, tools 3,100, models/trains 1,900, audio 1,700. The ride, stall, scenery and train model builders are about 30 percent of the total. They could load on a thread after the start (ModelRegistry is the one entry point and could take them by Lazy key), but the rides registry alone reaches 109 scripts and 38,000 lines, so the saving is nearer 8 percent of lines than 30 percent of time until that chain is cut too. Not built.

### Memory after the start

Static memory in the exported debug build after the handover, from the frame log: 149 MB headless, 258 to 263 MB windowed (332 MB while the shell is still compiling). One number before, none after: nothing was changed that moves it.

### Decision (lead, 2026-12-23)

Stage A stays and the 24-edge cut is not built now. The phone's own `coaster: shell ready at N ms` line decides whether it is ever worth it.

### Where this leaves the goals

- Front door in a third of the time: met (26 percent).
- Play answers within 100 ms of the door: only with the 24 edge cut. Today a tap before the shell is ready waits behind a visible note. On this PC that is up to 9 s, on a quiet PC less.
- First park no later than today: unchanged by Stage A.

## How to measure again

```bash
bash tools/bench/start_exe.sh 5 5 <exe> <exe> ...                  # headless, interleaved, through scripts/cpu.sh
LOG_FILE=<file> bash tools/bench/win_drive.sh <exe> <out> wait:1.5 click:0.5,0.507 wait:4 shot:note timeline:handover:45:6 shot:after
node tools/bench/name_graph.js . x mincut <sources> <sinks>        # what to cut
```

Not measured: export mode 0 (text), the release template, the phone.
