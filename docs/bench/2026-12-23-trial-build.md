# Trial build, 2026-12-23

A debug build of the side branch `wip/2026-12-23` (commit c3af48f, read only through `git archive`) in a copy outside the repo. Android debug APK and Windows debug exe, both with the template and the debug keystore that are on this PC. No release build, no release key, no upload.

- Godot 4.7.2.stable.official.ed1daf0bf. Machine: i7-10750H, 12 GB, GTX 1650 Ti.
- The PC was busy the whole time: four to eight other Godot runs (tests, captures) at once, and every Godot run waited for a free place. All times below are from that busy machine. Read them as an upper bound. A quiet machine is faster by an unknown amount, so do not use them to judge the phone.

## Build

| Step | Time |
|---|---|
| Wait for a free headless place | 12 s |
| Import of a fresh copy | 63 s |
| Android export | 78 s |
| Windows export | 21 s |
| Whole `scripts/build.sh all` | 3 min 6 s |
| `check_apk.sh` | 1 min 46 s (unpacks and scans 87 MB) |
| `check_windows.sh` | a few seconds |

| File | Size |
|---|---|
| `coaster-debug.apk` | 30.2 MB (the beta of 2026-12-16 was 28.3 MB) |
| `Coaster.exe` (one file, pack inside) | 101.6 MB |

## The APK

`scripts/check_apk.sh` result: OK, exit 0.

- Permissions: none. Not INTERNET either. `aapt2 dump permissions` and the manifest tree both list none.
- Package `io.github.bartbasi.coaster`, version code 1, version name 0.1.0. The same package, version code and signing certificate (SHA-256 `58f7b956...c55d`, CN=Android Debug) as the build of 2026-12-16, and the same certificate as the debug keystore on this PC. So it installs over the old copy and keeps the saved parks.
- Landscape: `screenOrientation` 11 (sensor landscape). Resizable: `resizeableActivity` true. Minimum SDK 24, target SDK 36.
- 64 bit only: `lib/arm64-v8a/libgodot_android.so` and `libc++_shared.so`. No other architecture.
- `allowBackup` false. Debuggable true (debug build, expected). No cleartext traffic flag.
- One exported activity alias (the launcher) and one exported receiver, the AndroidX profile installer, guarded by the system permission DUMP. No exported service or provider.
- Nothing from tools/, tests/, docs/, prototypes/ or scripts/ inside. LICENSE, NOTICE, OFL.txt and 216 data JSON files are inside.
- No path under a Users folder in any of the 944 files inside, in plain text or UTF-16.
- Every bundled part (Godot, AndroidX, Kotlin, kotlinx.coroutines, JetBrains annotations, JSpecify, Guava, libc++) is credited in NOTICE and README.md.
- The same check on the source tree of the copy (src, data, shaders, scenes, scripts, tools, tests, prototypes, project files, top level docs): no path under Users.

Size by part (kilobytes, stored in the APK / unpacked):

| Part | Stored | Unpacked |
|---|---|---|
| Godot engine library (arm64-v8a, debug template) | 24,868 | 74,396 |
| Game scripts (compiled) | 2,587 | 2,615 |
| Java code (dex) | 2,109 | 6,029 |
| libc++ | 444 | 1,342 |
| Manifest, resources, other | 237 | 277 |
| Other game files | 179 | 248 |
| Imported font and icons | 151 | 151 |
| Data JSON | 95 | 285 |
| Signature | 77 | 202 |
| Shaders | 25 | 55 |
| Total | 30,771 | 85,600 |

The engine library is 81 percent of the file. It is the debug template; a release build uses a smaller one. Everything the game made is under 3.5 MB.

One warning from aapt2, also in the 2026-12-16 build: the resource table points at `res/mipmap-anydpi-v26/themed_icon.xml`, which is not in the APK (Godot wrote the themed icon into `icon.xml`). The launcher falls back to the normal icon. It is cosmetic.

## The Windows folder

`scripts/check_windows.sh` result: OK, exit 0. The folder holds `Coaster.exe` only. A 64 bit x86 program. Version resource: product Coaster, company Play, Inc., copyright "Copyright 2026 Play, Inc.". No entry from tools/, tests/, docs/, prototypes/ or scripts/ in the pack (one mention of `docs/art/DIRECTION.md` sits in a comment inside a shader include file, not as a file). 216 data JSON files, LICENSE, NOTICE and OFL.txt inside. No path under Users inside.

## Start time on Windows (the exported exe, busy PC)

Measured with `tools/bench/win_drive.sh`: it starts the exe in a 1280 x 720 window, takes a small picture of the window every 0.1 s and clicks like a player.

| From launch | Time |
|---|---|
| Window exists (the boot picture shows) | 1.9 to 2.4 s |
| Front door on screen | 12.8 s (a first run, where the window stopped answering Windows until 13.6 s, agrees) |
| Tap on Start (Clover Meadow card) to the park on screen | about 2 s |
| Park picture steady (guests and water still move a little) | about 6 s after the tap |

Where the 12.8 s go. Godot's own startup (`--benchmark`, headless, the editor binary on the same source) is 0.25 s, and the window exists after about 2 s with the 100 MB pack. The rest, over 95 percent, is the game's first scene loading and compiling its scripts: the same run spent 31.7 s before the first line of a script ran (source scripts, which an export does not parse, so the exe is faster). The cause is that the first screen names classes (typed variables, `class_name`) and Godot loads and checks every script those names lead to, which is nearly all of src/. A phone CPU will be several times slower than this PC at that work. This is the thing to measure first on the Fold5.

Headless step by step (`tools/bench/start_bench.gd`, source run, CPU side only, no drawing):

| Step | ms |
|---|---|
| Shell and front door built | 39 |
| 3 frames | 10 |
| Audio director created | 1 |
| Mode screen built (first time: loads more scripts) | 3,715 |
| Campaign list built (20 parks) | 43 |
| Data definitions loaded (53 ride defs, 216 JSON files) | 241 |
| `new_park` Clover Meadow returned | 815 |
| First frame of the park | 66 |
| 30 more frames of the park | 332 |

The audio director costs 1 ms to create. If it makes its sounds later, when first played, that cost is not in these numbers. The biggest known pieces: script loading before the front door, 3.7 s more for the screens behind it, and 0.8 s to build a park.

Screenshots of the exe, taken by `win_drive.sh` from the copy of the branch (not the working tree): `docs/bench/2026-12-23-windows/front_door.png`, `campaign.png`, `sheet.png` (the Clover Meadow card) and `park.png`.

## What could not be measured

- Anything on the phone. None is connected. See `docs/bench/phone-plan.md`.
- A quiet PC. The numbers above are from a busy one.
- Frame times on the PC with a full park. That is `tests/render/busy_bench.gd` and belongs to the lead's list.

## The one step script

`scripts/beta.sh --ref wip/2026-12-23` ran end to end later the same day on a newer snapshot of that branch (901e471): copy, build, both checks, key check, results copied to build/trial/. Result OK, 858 s, of which 438 s were waiting for a free headless place. Import 57 s, APK export 55 s, exe export 41 s. APK 30.4 MB, all checks as above. The temporary copy was deleted by the script. The results folder under build/trial/ was deleted afterwards, as asked.
