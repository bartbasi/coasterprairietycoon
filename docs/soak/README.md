# Soak runs

How the long play tests work and where their reports are. Owner: qa-tester.

## The pieces

| File | What it is |
|---|---|
| tools/bot/play_bot.gd | The all-parks bot. It plays any scenario in data/scenarios/ through commands only. It keeps no state that changes a decision: every choice comes from the park and a hash of the seed and the day. So a park that is saved and loaded goes on exactly as the unbroken one. |
| tools/soak/soak_watch.gd | The daily checks. |
| tools/soak/soak_run.gd | One soak run: scenario, seed, months. Prints one line per problem with the command to see it again (with `--care` or `--prosper` when the run used it). A park with cash below zero at more than six month ends in a row is a `cash_below_zero` problem, even when the game does not end it. |
| tools/soak/soak_report.gd | Writes the report of a run to this folder. |
| tools/soak/run_round.sh | One run per park, one Godot at a time. |
| tools/soak/run_long.sh | One long soak split into runs of a few months. Each run loads the park the run before saved. |
| tools/bot/prosper_bot.gd | The bot for a park that should grow (`--prosper`). It keeps a cash reserve, takes a loan only while earning, builds the kinds of ride it has none of first, adds the ready-made coaster designs in data/designs/, replaces worn rides and lets staff go when the park shrinks. Not tuned: in the sandbox it holds about 250 guests for six months with a lot of unspent cash, then grows (see the QA report). |
| tools/bot/care_bot.gd | The careful bot (`--care`), for long runs of a park that does well: a handyman for every 120 guests, a mechanic for every 3 rides, guards where vandalism is on, stalls by guest number, a bench and a bin beside every stall, a new ride whenever cash allows and there are 30 guests or more a ride, worn or very old rides taken down, the game's suggested prices, nobody let go. Player commands only. In the sandbox it reaches 1,700 guests in year 2, in Clover Meadow 1,900. Since 2026-12-25 it also builds tracked rides as a person would (a coaster early, then one for every four or five flat rides, a two-train design every second time, trains set to the most the track allows) and takes the cash card's ways out: a loan while the bank lends, staff let go when cash is short. |
| tools/bot/goal_bot.gd | The campaign bot (2026-12-24), for the question "can a sensible player win this park, and when". It reads the goal page (guests, rating, ride income, coasters, park value, loan, rescue) and plays for it: rides picked by guest room per dollar, ahead of the guests; ready-made coaster designs placed near the paths for coaster goals; a loan goal builds up to the value and then repays; staff zones back to the whole park; loans taken while the park earns; since round ten also the care bot's cash card steps (a loan while the bank lends, surplus staff let go every 12th day when cash is short). Player commands only. See docs/reviews/qa-campaign-2026-12-24.md. |
| tools/soak/land_probe.gd | Counts the land for sale beside a park, asks the game whether a 14 by 14 block can be bought, and lets the goal bot try it on ten days. Places nothing (a fresh park). Written to find out why a coaster goal never bought land. |
| tools/bot/thrifty_bot.gd | The thrifty bot (2026-12-25), a second style for the same question: cheap gentle rides first, one ride at a time and only from profit, few staff and stalls, the game's own prices, no loan taken, the loan repaid whenever cash is above two months of costs once the goal's rides stand. Used to tell a park that is too hard from a bot that spends too much. |
| tools/soak/campaign_run.gd | Plays one campaign park with that bot (or `--bot=thrifty`, `--bot=rush`, `--bot=care` or `--bot=sensible`; `--ledger` adds a line a month with every ledger line that moved, a `research` line when something new was researched and a `coasters` line when the coasters change (type, name, excitement, open, trains owned and most allowed, trains on the track, cars, cycles, laps each train has run), `--start-rides=N` sets how many rides the thrifty bot builds before it goes one at a time) until it is won, lost or past its deadline, and prints a line a month with the parts of the goal. `--seconds=N` makes a run stop after N seconds of real time, save and exit with code 3, so a long park can go on in pieces of under two minutes. |
| tools/soak/attach_probe.gd | Places a ready-made design at the positions where it fits, asks the game gate check for every spot along the station, runs the one tap Connect plan (`RideLink.plan_ride`) and says if the ride is joined. Prints counts and the top reasons, and the distance to the nearest path for each position. `--scenario=` and `--design=a,b,c`. |
| tools/soak/park_map.gd | Prints a park saved by `campaign_run.gd --save=SLOT` as text, one character a tile (# not owned, . free, P path, R ride, T track, S stall, G gate, t scenery). `--load=SLOT --load-dir=NAME`. Written to see why a coaster had no place to join the paths. |
| tools/soak/campaign_batch.sh | Runs campaign_run.gd over a list of parks, one after the other, through scripts/cpu.sh, and goes on from the last save when a run is cut. One log a park. |
| tools/bot/sensible_bot.gd | The first-time player of the question "can a sensible player earn money": five flat rides, two food and two drink stalls, a restroom, two handymen, a mechanic, benches and bins, the game's suggested prices every month, no loan, no research, no marketing. |
| tools/soak/sensible_run.gd | Plays that bot and prints a line a month: guests, income, costs, what guests thought, why they left, the prices, and at the end what every guest is doing and how each ride rates. `--no-groups` turns the scenario's groups off to measure what they cost. |
| tools/soak/guest_probe.gd | Loads a park a soak run saved, plays it on without the bot and prints one guest and what the path graph says about its way out. |
| tools/soak/tick_probe.gd | Loads a saved park, plays it on and prints every tick over a limit with the time of each part and the events of that tick, and the mean of each part. |
| tools/soak/save_load_time.gd | Times saving and loading a saved park at rising guest numbers, up to 2,000, letting guests in at the gate the way the bench does. |
| tools/soak/ride_list.gd | Loads a saved park and lists every ride with its state, condition, age and mechanic. With `--days=N` it plays N days on without the bot and lists again. |
| tools/soak/design_fit.gd | Tries every ready-made design in data/designs/ at positions spread over the owned land, in four turns, with the game's own check, and counts the refusals by code. Three passes: as the land is, with the scenery on owned land taken away, and with all land for sale bought. Places nothing. |
| tools/bot/first_hour.gd, finger.gd, first_hour.sh | The first hour of a new player, by finger (2026-12-24). It starts the real game at Fold5 size, taps and drags with real touch events and follows the tutorial card, then plays Clover Meadow and Brookside Commons through the real UI. `finger.gd` is the touch driver (tap, hold, drag, pinch, mouse wheel for lists, a check that nothing sits on a button, pictures). Prints `FINDING|`, `STEP|`, `TAPS|`, `TASK|` and `FH|` lines. Pictures go to docs/soak/first-hour/. Report: docs/reviews/qa-first-hour-2026-12-24.md. Run it with `bash tools/bot/first_hour.sh window 1800 --phase=all` (one window at a time, through scripts/gpu.sh; `--phase=gates` or `--phase=park` for one part; `headless` instead of `window` has no pictures). Every run starts on an empty app data folder, so no saves are touched. |
| tools/bot/second_hour.gd, second_hour.sh (uses finger.gd) | The second hour, by finger (2026-12-24). Five new rides (packs A, D, G, I and one track ride) get a queue and an exit drawn by finger, are opened and waited for; one is repainted, one renamed, one repriced, the ride pages are read; a looping coaster is built to a closed circuit with entrance, queue and exit; then 30 tries at joining a queue to a path (shaky, from the path, slow, at the screen edge, beside a button, on a slope, three zoom steps, camera moved by pinch and two finger drag). Prints `JOIN|`, `JOINSUM|`, `JOINMISS|`, `RIDE|` and the first hour's lines. Pictures go to docs/soak/second-hour/. Report: docs/reviews/qa-second-hour-2026-12-24.md. Run it with `bash tools/bot/second_hour.sh window 3300 --part=all` (`--part=rides`, `join` or `coaster` for one part, `--park=clover`, `--tries=30`; one window at a time through scripts/gpu.sh). Fresh app data each run. |
| second_hour.gd parts added 2026-12-25 | `--part=hand` builds a coaster by finger with lift, drop and two turns, closes it, tests it, opens it, then cuts pieces out. `--part=trains` sets two trains and puts in a block brake. `--part=designs` places the ready designs Anvil Top and Rusty Pick Run, tests and opens them. `--part=designer` opens Anvil Top in the Track designer. `--part=cash` spends the cash down, waits below zero and taps each way out on the cash card (use `--park=sandbox128` for it). A cover screen run: `SH_RES=1158x452` with `--size=1158x452 --density=2.08` (the bot types the ride name in the search box there). Pictures: docs/soak/second-hour/third-round/. |
| second_hour.gd parts added 2026-12-26 | `--part=panels` opens the stall, guest, staff, manage (every tab) and settings panels and prints panel sizes in dp. `--part=special` (use `--park=clover`) waits for month 3 and sets today's special from the Extras tab. `--part=resize` (use `--part=rides,resize`) changes the window between the inner shape and the cover shape with a ride panel open, in a path stroke, in the ride camera and in a half built track. Shapes: inner is `--resolution 1088x906` with density 2.316 (829 x 690 dp), cover is 1088x425 with density 3.136 (881 x 344 dp). `--part=trains` now ends with a second train, a new test, Open and 100 s at 4x. Every dump also audits controls off the screen, cut off text and the hinge band. Report: docs/reviews/qa-fourth-round-2026-12-26.md. |
| tools/bot/survey.gd | Prints what each scenario starts with. |
| tools/soak/drift_probe.gd | Plays a park to a tick, saves and loads it, then steps both copies and prints the first tick where they differ and which part differs. |
| tools/soak/repro_cut_exit.gd | Shows the two exit path findings of the QA report by cutting a ride's exit path as a player could. |
| tests/integration/test_all_parks.gd | The short version: three parks, three game months each, under a minute. |

The older tools/soak/soak.gd, long_checks.gd and tools/bot/autopilot.gd play Clover Meadow only. They are kept because tests use them.

## Commands

```
godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=s05_old_gristmill_fair --seed=1 --months=12
tools/soak/run_round.sh 3 1                      # every park, 3 months, seed 1
tools/soak/run_long.sh s08_twin_ponds_estate 1 60 12   # 5 years in runs of 12 months
LIMIT=118 EXTRA=--prosper MONTH_LINES=1 tools/soak/run_long.sh sandbox_meadow 1 36 3   # short runs for the quick place of scripts/cpu.sh
START=15 LIMIT=118 EXTRA=--prosper MONTH_LINES=1 tools/soak/run_long.sh sandbox_meadow 1 36 1   # carries on after a run that was cut off
LIMIT=900 EXTRA="--care --hashes" MONTH_LINES=1 KEEP=1 tools/soak/run_long.sh sandbox_meadow 11 120 12   # ten years of a careful park, with a HASH line every month
godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=ID --seed=N --months=12 --care --hashes --tag=a   # twice with --tag=a and --tag=b, then compare the HASH lines
godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=ID --seed=N --stop-tick=T --care --save=SLOT --tag=x   # play to a tick and keep the park, for guest_probe, tick_probe and save_load_time
godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=ID --seed=N --months=3 --probe   # time of each part of a tick, from Park.probe
godot --headless --path . --script res://tools/soak/sensible_run.gd -- --scenario=s09_windmill_ridge --seed=1 --months=6
godot --headless --path . --script res://tools/soak/design_fit.gd -- --scenario=s09_windmill_ridge --positions=100
godot --headless --path . --script res://tools/soak/soak_run.gd -- --scenario=ID --seed=N --stop-tick=T --inspect=guest:12
```

The last one is the shortest way to see a problem again: it plays from the start to tick T, prints every field of the named objects and stops. The bot is deterministic, so it is the same every time.

## Two things to know about repeating a problem

1. The bot is deterministic for one version of the bot and one version of the game. Change either and the same seed gives another park. The repeat commands in a round file are valid for the code of that run only.
2. A long run is split into runs of a few months, and each run loads the save of the one before. A loaded park now continues like the unbroken one (QA report, finding 7, fixed), but the bot's own state and the resume checks still differ between a split and an unbroken run, so the repeat command of a problem found after the first run does not reproduce it from the start. Repeat it with the same split: tools/soak/run_long.sh with the same arguments, or the same chain of `--save` and `--load` runs, ending with `--stop-tick=T --inspect=...`.

Every command above goes through `bash scripts/cpu.sh SECONDS --path . ...` when it runs on the shared machine (it adds --headless and the time limit). With 120 seconds or less it gets the quick place, so cut long runs into pieces with `--save=SLOT` and `--load=SLOT`, or use run_long.sh with LIMIT=118. A piece in a big park with 500 guests can take longer than that because of the bot (about 1 s a game day, up to 4 s in the biggest parks), so use one month per piece there.

## Notes on the bots

- play_bot.gd: since this round it also runs `_extras` every 7th game day (cancels a pending demolition, sells a stall when it has more than 8, demolishes a flat ride when it has 4 or more, places one path piece and takes it back with the `inverse` commands the game returns), rolls a ride back when the game refuses it with `entrance_not_connected`, `exit_not_connected` or `exit_cut_off`, and checks with `ParkWatch.joined` that its entrance and exit paths join the park's paths. A run that shows fewer rides than an older run may be this demolishing, not a problem.
- prosper_bot.gd: the `--prosper` bot, not tuned. In the sandbox it grows to 600 to 650 guests in three years and never to 1,000.
- sensible_bot.gd: not for soak runs. It plays like a careful first-time player and is used by sensible_run.gd and nothing else.

Options added on 2026-12-24: `--care` (the careful bot), `--hashes` (a HASH line at every month end: state hash, guests, rides, cash, save and load seconds), `--tag=NAME` (a separate save folder, so two runs of one park and seed can go at once). Every month end the run now also loads the file it just saved and compares the hash with the park in play (problem `hash_after_load`), and times the load (`slow_load` over 3 seconds). run_long.sh takes NO_RESUME=1, START=n, KEEP=1, LIMIT, EXTRA and MONTH_LINES (see its first lines).

## What is checked

Every game day: cash equals the ledger; no guest in one place and state for 3 days or more than its own state allows; no guest queuing or staying past its own limits; no guest more than 20 days on its way out; no ride closed with riders for 10 game minutes; no open ride with a line that runs nothing for 10 game minutes; no staff member in one place for 8 days or working past the end of its job; no NaN or infinite position; counts inside far limits.

Every game month: memory, objects, size and time of a save, and the average tick time (budget 2 ms). Every third month the saved form is scanned for values that are not allowed.

On a few chosen days: save, load, compare the hash, run the loaded copy and the original for two days with the same bot, compare again.

At the end of a run: memory and save size over the last two thirds of the run.

Script errors the engine logs while the run goes are problems too.

## Reports

soak-DATE-SCENARIO-sSEED-tFROM-TO.md is one run (FROM and TO are game months). round-*.txt and long-*.txt hold the result lines of a round or a long soak. The QA report of the day is docs/reviews/qa-DATE.md.
