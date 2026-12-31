# Coaster Prairie Tycoon: standing rules

Coaster Prairie Tycoon is an original theme park management game for Android phones and Windows PCs, built in Godot 4.7.2. The player lays out a park, builds coasters piece by piece, and runs the park's money, guests and staff. Bart Basi owns the project. These are the rules for everyone who works on the code, human or not. Read this file, docs/ARCHITECTURE.md and the part of docs/DESIGN.md your change touches before you start.

## Fixed decisions

- Engine: Godot 4.7.2 stable (`4.7.2.stable.official.ed1daf0bf`), the standard build, not .NET. Check API names against the 4.7 class reference before relying on recall.
- Renderer: Mobile.
- Language: GDScript, statically typed everywhere (typed variables, parameters and return values). No C#, no GDExtension, no addons, no plugins. project.godot treats untyped declarations as errors.
- Targets: Android and Windows. Landscape. On a foldable, the full inner screen is used when it is open.
- View: a true 3D scene with an orthographic camera at a fixed isometric angle, rotating in four 90 degree steps, with pinch zoom. The ride camera switches to perspective.
- Free for ever. No ads, no in-app purchases, no sign in, no analytics, no leaderboards, no timers that sell skips, no real money anywhere.
- Network: none. No network code anywhere. Release builds request no Android permissions, not even INTERNET.
- The only exits from the app hand a fixed constant address to another app on the device: Buy me a coffee (`https://buymeacoffee.com/playinc`), the source code link, freeplayinc.org, and Send feedback (the email app, to bartbasi@gmail.com). All four live in src/app/links.gd, the only file that may call `OS.shell_open`. Tests replace the opener so nothing real opens.
- Copyright line, exactly: `Copyright 2026 Play, Inc.` About also says "Made by Bart Basi". NOTICE and the attribution term say "Designed and written by Bart Basi, with assistance from Claude."
- License: GNU GPL version 3 with the three section 7 terms in NOTICE. LICENSE is the official gnu.org text, byte for byte (MD5 `1ebbd3e34237af26da5dc08a4e440464`). Never edit it. UI copy never counts the terms: say "with additional terms".
- Source file header on every `.gd` and `.gdshader` file, checked by a test. Line 1 is the game's name from project.godot, then the copyright line:
  `# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.`
  `# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.`
  In a `.gdshader` file the two lines start with `//` instead of `#`.
- Assets: every model, animation, texture, sound and piece of music is made by code in this repo. No image, audio or asset pack files from outside. Approved third party files: the GPL text, and the Outfit font with its OFL.txt (src/theme/fonts/, unmodified). Anything else needs the owner's yes first. Every asset is logged in docs/ASSETS.md.
- Originality: the game has its own name, art, sounds, music, scenario names, maps, text and numbers. No other game's name appears anywhere in the game or the repo. No sprite, sound, scenario, park layout or stat table is copied from any game. No code is ported from any other project; all code is written new. Ride names are generic. Where the common name of a ride is a maker's trademark or model name, the game invents one.
- Content stays non-gory, suitable for everyone.

## Rules for code

- docs/ARCHITECTURE.md is the contract. Build against it. Change it before you change a public name, parameter or return type.
- Keep it simple. No features, settings or abstractions beyond docs/DESIGN.md. Ideas go in the pull request text or an issue, not in the code.
- Priority for every decision and fix: security and bugs first, then fun and polish.
- Writing style, in docs, UI text, code comments and commit messages: plain, like a person talking. No em dashes and no double hyphens in prose (command line flags inside code formatting are fine). Short sentences. No marketing voice.
- The simulation runs in plain classes with no UI, Node or rendering dependencies, on a fixed tick with a seeded random number generator. It never reads the frame delta, the clock or an unseeded random source. The same seed and the same inputs must give the same park.
- Every ride, stall, scenery item and coaster type is a data definition plus a mesh builder. Adding one must not change the core.
- Simulation logic never loops over a Dictionary (the order changes after a load). `check()` and every other read are pure: only a tick step or an applied command may create or queue simulation state. The simulation runs on one thread.
- Saves: JSON only, read through the JSON parser. Every JSON number loads as a float, so check for a whole number in range and cast it; 64-bit values are saved as strings. Never `str_to_var`, `bytes_to_var`, `FileAccess.get_var`, `ConfigFile`, `load()` or any loader that can create objects from file data. Validate every loaded field (type, range, shape) and fall back safely to defaults. Write atomically (temp file, then rename) and handle a failed rename. Put a far ceiling on loaded numbers to refuse tampered saves, never a limit a real player can reach. Every older save format still in the repo must keep loading.
- Autosave, and save on every app pause and focus loss. A phone call must never cost the player a park.
- Every outbound address is a constant, written once, never built from input.
- Color is never the only signal. Text meets 4.5:1 contrast, checked by a script. Touch targets are at least 48 dp. Respect safe areas.
- Never write a personal path or a Windows user name in a committed file. Use `%TEMP%`, `%APPDATA%` or `%USERPROFILE%` style placeholders.
- Keep editor and test memory modest: the project is developed on a machine with 12 GB of RAM and 4 GB of video memory.
- Keep every file parseable at all times. Check a file right after writing it: `timeout 60 godot --headless --path . --check-only --script res://<file>`.

## Commands

Run Godot commands from the repo root in Bash.

```bash
godot --headless --path . --import                            # build the class cache (fresh clone, or after adding a class_name)
godot --headless --path . --quit                              # project opens and runs
godot --headless --path . --script res://tests/run_tests.gd   # all tests; exit code 0 means every test passed
bash scripts/test_all.sh                                      # all tests on a clean copy of HEAD, several at once. --worktree tests the working tree
```

After adding a class_name, run the import command again. Building and installing are in docs/release.md.

## Writing tests

- Put tests in `tests/<area>/test_*.gd`. Each file starts with `extends "res://tests/base_test.gd"`.
- Every method named `test_*` runs on a fresh instance. Tests are synchronous.
- Seed every random generator so results repeat.
- Optional hooks: `before_each()`, `after_each()`.
- Helpers: `assert_true`, `assert_false`, `assert_eq`, `assert_ne`, `assert_null`, `assert_not_null`, `assert_near`, `fail`.
- A script error raised while a test runs (a null access, for example) counts as a failure.
- `-- --only=sim,track` after the test command runs only those folders under tests/. A filter that matches no file fails the run.
- tests/project/ checks the source file header on every `.gd` and `.gdshader` file, the LICENSE MD5, the NOTICE credit lines, that no other game is named, and the security baseline (no network classes, no unsafe loaders, one file that opens addresses, game code never reaches into prototypes/, tools/ or tests/).

## Environment notes

- `godot` on PATH should be the 4.7.2 standard build. From Bash it returns real exit codes. In PowerShell it only waits and returns an exit code when its output is piped.
- Other Godot runs may be going on at the same time. Never end Godot processes by name. End only a process you started, by its PID, and wrap long runs in `timeout`.
- Screenshots need a real window: run Godot without `--headless`. Tools for it are in tools/capture/.
- `python` on a fresh Windows machine can be the Microsoft Store stub, which fails. Use Node for scripts.
- Android builds need the Android SDK (platform-tools and build-tools), JDK 17 and the Godot 4.7.2 export templates (`%APPDATA%\Godot\export_templates\4.7.2.stable`). Keep keystores outside the repo, for example in `%APPDATA%\Godot\keystores\`.
