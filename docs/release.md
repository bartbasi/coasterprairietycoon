# Building, releasing and installing

This file has two halves. The first is the signed release for Google Play (an `.aab` to upload and an `.apk` to share). The second is everything for the test builds: debug APK, Windows exe, install on the phone, tests, benchmarks.

Creating the release key, signing and every upload are done only by the owner. The scripts here never create a key and never upload.

| | |
|---|---|
| App name on the phone | `package/name` in export_presets.cfg (the game's name, today "Coaster Prairie Tycoon") |
| Package (app ID) | `package/unique_name` in export_presets.cfg. It can never change once the app is on Play. |
| Version | 1.0, version code 1. Set by `scripts/set_version.sh`, which writes every place at once. |
| Android | 7.0 and newer (min SDK 24, target SDK 36), 64 bit ARM phones only (arm64-v8a), landscape, resizable for foldables |
| Permissions | none, not even INTERNET |
| Network, ads, analytics, accounts | none |

Nothing in the scripts is typed with the game's name. File names come from the last part of the package (`coaster` today), the app name from project.godot. When the name changes, see "Renaming" at the end.

## The release key

Created once, by the owner. The key lives outside the repo, in `%APPDATA%\Godot\keystores\`, and the names follow the package (the last part of `package/unique_name`, called `<name>` here):

- `<name>-release.keystore`: the upload key (PKCS12, alias `<name>`, RSA 4096, valid until 2054)
- `<name>-release-password.txt`: a line `password: <text>`. An optional second line `alias: <alias>` is for a key whose alias is not `<name>`.

Make it like this. The password is made and written without ever being shown. Nothing here prints it:

```bash
name=coaster                                   # the last part of the package
dir="$(cygpath -u "$APPDATA")/Godot/keystores"
pw="$(node -e "process.stdout.write(require('crypto').randomBytes(24).toString('base64url'))")"
printf 'password: %s\n' "$pw" > "$dir/$name-release-password.txt"
KEYPW="$pw" keytool -genkeypair -keystore "$dir/$name-release.keystore" -storetype PKCS12 \
  -alias "$name" -keyalg RSA -keysize 4096 -validity 10000 \
  -dname "CN=Bart Basi, O=bartbasi" -storepass:env KEYPW -keypass:env KEYPW
unset pw
bash scripts/release.sh --key-info             # prints the alias and the certificate SHA-256
```

Then record the SHA-256 (it is public, the store's app signing page shows it) in `scripts/release_cert.sha256` and commit it. `release.sh` and `check_release.sh` refuse any other key, so a wrong or swapped key can never sign a release.

Back up both files somewhere private and safe, such as a password manager or private cloud storage. Never in the repo, in a chat or in an email. Every update must be signed with this key, and so must every APK that is shared directly: a phone refuses an update signed with another key. With Play App Signing, Google can reset a lost upload key after a support request. For APKs shared directly a lost key cannot be recovered: everyone would have to uninstall the game and lose their saves.

git ignores `*.keystore`, `*.jks`, `*.p12` and `*.password`. export_presets.cfg holds no key path, user or password. Godot reads them from `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`, which only `scripts/release.sh` sets, for that one run. Never use a release key for a debug build, and never the debug key for a release.

## Build the release

Three Android presets are in export_presets.cfg:

| Preset | Output | What it is |
|---|---|---|
| `Android` | `build/<name>-debug.apk` | the debug APK, debug key, for testing (`scripts/build.sh`) |
| `Android release APK` | `build/release/<name>-<version>-<code>.apk` | a signed APK to share. No Gradle: the same export template as the debug APK. |
| `Android release AAB` | `build/release/<name>-<version>-<code>.aab` | the Android App Bundle for Play. Gradle build on, AAB format. Only this preset uses Gradle. |

All three build arm64-v8a only, ask for no permission, and have the same icons, filters and screen settings. `check_release.sh` proves that by comparing the presets line by line.

Before the build, the commit must hold: the presets with the right version, `config/version` in project.godot (the same text as the version name), and `scripts/release_cert.sha256`. Then, from any folder in Git Bash:

```bash
bash scripts/release.sh               # builds HEAD
bash scripts/release.sh --ref <ref>   # builds another commit, branch or tag
bash scripts/release.sh --key-info    # shows the key's alias and SHA-256, builds nothing
```

The script builds from a copy of the commit made with `git archive`, in `build/r.XXXXXX`, so the busy working tree is never part of a release and no git command that changes anything runs. Files that are not committed are not in the release. The scripts that build and check are the commit's own. In order, it:

1. Checks Godot is 4.7.2.stable and that the commit has the release scripts and the recorded certificate.
2. Reads the key and password from the two files, hands them to Godot only through `GODOT_ANDROID_KEYSTORE_RELEASE_*` for this run, and checks that the key's SHA-256 is the recorded one. It never prints the password and never falls back to the debug key. A missing or wrong key stops it before anything is built.
3. Unpacks Godot's Android build template (`android_source.zip` from the export templates) into the copy, with the Gradle daemon off.
4. Imports the copy, then exports the APK and the AAB, each retried up to three times. Every Godot run goes through `scripts/cpu.sh`, so it waits its turn and for free memory. The output goes through a filter that hides the password, the key paths and the account's folders.
5. Runs `scripts/check_release.sh` on both files. Only when it passes are the files copied to `build/release/`, with a `.txt` that names the commit, the version, the certificate SHA-256 and the SHA-256 of each file.

Measured on 2026-12-31 on the quiet PC with a throwaway key: the fresh import of the copy took 40 seconds, the APK export 25 seconds, and the check of the two files about 1 minute. The AAB with Gradle has not been run yet (expect several minutes, more on the first run). It needs about 2.5 GB of free memory and a few GB free on C:. Run one Godot process at a time. Environment settings, all optional: `KEY_NAME` (use another key file name), `KEYS_DIR` and `RELEASE_CERT_SHA256` (both only for a test with a throwaway key).

The first Gradle run may download Gradle's own build parts to the PC (a plugin marker file, libraries, a few hundred MB at most). That is build tooling. Nothing is added to the app, which has no network code. The Gradle cache is `%USERPROFILE%\.gradle`. If the first build has to download, the lead decides whether to let it.

The repo path may not hold a space (Gradle does not like it). A short path such as `C:\work\game` is fine.

## Check the release files

`release.sh` runs this at the end. To run it alone, on files made elsewhere too:

```bash
bash scripts/check_release.sh [apk] [aab]     # default: build/release/<name>-<version>-<code>.apk and .aab
```

Exit code 0 is a pass, 1 a failure, 2 only a part that is not credited. It checks the APK and the AAB for:

- package, version code and version name against the presets (the three Android presets must agree, and project.godot's `config/version` must be the version name), and target SDK 36;
- not debuggable; `allowBackup` false; a landscape, resizable activity and the configChanges a foldable needs;
- no permission at all, not even INTERNET. It looks at the merged manifest, so it also sees what Gradle adds. It fails on any `uses-permission`, `permission`, `queries`, `service` or `uses-library` element and on any component that Godot's template does not have, and prints every component with its exported flag and authority;
- the signature: v2 or newer for the APK, a verified jar signature for the AAB, the certificate SHA-256 (printed, and equal to the recorded one), not the debug key, valid past October 2033 (Play's rule);
- arm64-v8a native code only, and every library's loadable segments aligned to 16 KB (read from the ELF headers). Stored libraries must also start on a 16 KB boundary in the file (zipalign);
- no file from tools/, tests/, docs/, prototypes/ or scripts/, no key, password, script, document or log file, no `.git`;
- LICENSE, NOTICE and the font license inside and byte for byte the repo's files; the files under data/ are the same set as in the repo; the three launcher icon layers are inside;
- no path under a Users folder, and no key folder or project folder name, in any file inside;
- every bundled Java package and native library is credited in NOTICE and README.md (the About screen must list the same parts: look at it by eye);
- the file size, by part.

An AAB's manifest is protobuf, which aapt2 cannot read inside the bundle. The script copies `base/manifest/AndroidManifest.xml` and `base/resources.pb` into a small zip that aapt2 reads. In the AAB the game's own files sit in the install time asset pack (`assetPackInstallTime/assets/`).

Known and accepted in the manifest: one exported receiver, `androidx.profileinstaller.ProfileInstallReceiver`, guarded by the system permission `android.permission.DUMP`, so only the system can send to it. It is not a permission the app requests. The template also has `<profileable shell=true>`, which lets the phone's shell tool take a profile. Two providers share one authority in the APK (`FileProvider` and `androidx.startup.InitializationProvider`). Android keeps one of them. Nothing is exported by either, and the check prints a note.

By hand, the same facts:

```bash
C:/Android/Sdk/build-tools/36.1.0/aapt2.exe dump badging build/release/<file>.apk | head -5
C:/Android/Sdk/build-tools/36.1.0/aapt2.exe dump permissions build/release/<file>.apk
C:/Android/Sdk/build-tools/36.1.0/apksigner.bat verify --print-certs build/release/<file>.apk
jarsigner -verify build/release/<file>.aab
keytool -printcert -jarfile build/release/<file>.aab
```

## Version codes

Play refuses a version code it has already seen. Raise the code by at least 1 for every upload. The name and the code are set together, in all three Android presets and in project.godot, with one command:

```bash
bash scripts/set_version.sh 1.1 2            # a dry run: lists the changes
bash scripts/set_version.sh 1.1 2 --apply    # makes them
```

It refuses a code lower than the current one. The first release is 1.0, code 1. `config/version` in project.godot is the lead's file. For 1.0 it must read `config/version="1.0"` (it is `"0.1"` now). `check_release.sh` fails while the presets and project.godot disagree.

## What a release build does differently

Both the debug and the release export are made from an export template, so `OS.has_feature("template")` is true in both. Saves, settings and the sound cache sit in the same folders in both. Only `OS.is_debug_build()` tells them apart. Every use of it in src/:

| Where | Debug build | Release build, what a player sees |
|---|---|---|
| `src/app/main.gd`, start | adds `FrameLog` (frame time lines every 10 s, long frame lines) | no frame log |
| `src/app/main.gd`, warm up | prints how long each warm up step took | nothing printed |
| `src/app/main.gd`, `_timing_run` | starts `phone_bench` or `render_probe` when a mark file is in the app's own storage | never starts them. A mark file does nothing. |
| `src/render/render_probe.gd`, `begin` | runs, and moves saves to a bench folder | returns false at once |
| `src/save/save_store.gd`, `use_bench_folder` | allows the bench folder | returns false |
| `src/ui/ui_app_shell.gd`, park opening | prints the opening times | nothing printed |
| `src/ui/ui_settings_panel.gd` | shows the "Test build" heading and the "Open all parks" switch in Settings | no such switch |
| `src/ui/ui_settings.gd`, `apply_test_build` | `CampaignProgress.open_all` follows the saved switch (default on), so every campaign park is open | always false: parks open only by winning. A saved `open_all_parks` value from an older file does nothing. |

So a player of the release sees the normal campaign unlocking, no test switch, and no log lines from those places. Four `print` calls in `src/app/main.gd` are not behind the check ("front door", "ride models warm", "definitions loaded", "shell ready"). A release build writes those four timing lines to the phone's system log. They hold no personal data. `has_feature("mobile")` and `has_feature("android")` (camera, view quality, UI scale, tool host) are about the device, not the build. `assert` calls are removed in a release export.

## What gets uploaded

Only the owner uploads. No script and no agent does.

- `build/release/<name>-<version>-<code>.aab`: the bundle for Google Play.
- `build/release/<name>-<version>-<code>.apk`: a signed APK to send to people directly. On the phone: open it, allow installing from that app when asked. Play Protect may warn that it does not know the app. "Install anyway" is fine for your own build. The release APK is signed with the upload key and the debug APK with the debug key, so neither installs over the other. Uninstall the first one first. That deletes its saved parks.
- `build/release/<name>-<version>-<code>.txt`: the record of the build (commit, certificate, file hashes). Keep it with the files.

Use Play App Signing: on the first upload accept the default, "Let Google manage and protect your app signing key". The local key is then the upload key. Internal testing comes first: Testing, Internal testing, Create new release, upload the `.aab`, add release notes, Review, Start rollout. Install from the Play link on the phone and play for a while. Then production. The store text, graphics, privacy policy and the data safety and content rating answers are in `docs/store/` once Phase 6 writes them.

## Before every release

1. The tests pass on the commit to release: `bash scripts/test_all.sh` (see below).
2. The commit holds the version, `scripts/release_cert.sha256`, and the licence and credit files (NOTICE, README.md, About list the same parts).
3. `bash scripts/release.sh` ends with `Release built` and the check inside it with `RESULT: OK`.
4. Install the `.apk` on the phone (uninstall a debug copy first) and look: the front door, a campaign start with only the first park open, the Settings screen without a test switch, About, the launcher icon, the Buy me a coffee and feedback buttons.
5. `adb shell dumpsys package <package>` on that phone lists zero requested permissions, and the log at start shows no provider error.

## One time setup on this machine

- Godot 4.7.2 stable on PATH as `godot`.
- Export templates in `%APPDATA%\Godot\export_templates\4.7.2.stable`: the Android ones and the Windows x86_64 ones (`windows_debug_x86_64.exe`, `windows_release_x86_64.exe` and the two console wrappers). They come from the official 4.7.2 stable release at github.com/godotengine/godot-builds. Check the published SHA512 before unpacking.
- Godot Editor Settings: Android SDK `C:\Android\Sdk`, JDK 17 and the debug keystore (`%APPDATA%\Godot\keystores\debug.keystore`). Never use a release keystore for a debug build.

## Test builds in one step

```bash
scripts/beta.sh                    # builds the working tree in place (build/), then checks both
scripts/beta.sh --ref <branch>     # builds a read only copy of a branch or commit, checks it,
                                   # copies the results to build/trial/<branch>/, deletes the copy
```

Both run `build.sh all`, `check_apk.sh`, `check_windows.sh` and the key check of `phone_check.sh --self-check`, and exit 0 only when all pass. With `--ref` the scripts come from this tree and the game from the ref, nothing in build/ outside build/trial/ changes, and no git command that changes anything runs. It uses the debug keystore only. It never signs a release. The permissions of the built manifest get a line of their own: `PERMISSIONS in the manifest: none`. Any permission, one the engine's debug template adds included, or a manifest that cannot be read, prints the names and fails the run. `scripts/check_apk.sh <apk>` does the same check on any APK, a release one too.

Plan for time: about 3 to 4 minutes on this PC when it is quiet (import 1 minute, the APK 1.5 minutes, the exe 20 seconds, the checks 2 minutes). Every Godot run waits for a free headless place (the same places as `scripts/cpu.sh`, four at once) and the build prints how long it waited. On a busy day that wait can be many minutes.

## Build the test builds

In Git Bash, from the repo root:

```bash
scripts/build.sh all          # both
scripts/build.sh android      # build/coasterprairietycoon-debug.apk
scripts/build.sh windows      # build/windows/CoasterPrairieTycoon.exe (one exe, pck embedded)
scripts/build.sh windows --release
```

PowerShell does the same: `powershell -ExecutionPolicy Bypass -File scripts\build.ps1 all`.

The build prints the commit and warns when the tree has uncommitted changes. `--require-clean` turns the warning into a failure.

## Check the debug APK

```bash
scripts/check_apk.sh          # build/coasterprairietycoon-debug.apk
```

It lists everything the APK bundles and fails when the manifest requests any permission, when native code other than arm64-v8a is inside, when a file from tools/, tests/, docs/, prototypes/ or scripts/ is inside, when LICENSE, NOTICE, the font license or a data/*.json file is missing, when backup is on, or when an exported service, provider or unguarded receiver exists. A debug APK is debuggable and debug signed. That is expected and the script says so.

Known and accepted in the manifest: one exported receiver, `androidx.profileinstaller.ProfileInstallReceiver`, which Godot's Android library adds. It is guarded by the system permission `android.permission.DUMP`, so only the system can send to it. It is not a permission the app requests.

## Check the Windows build

```bash
scripts/check_windows.sh          # build/windows/CoasterPrairieTycoon.exe
```

It fails when the folder holds anything but the exe, when the exe is not a 64 bit x86 program, when a file from tools/, tests/, docs/, prototypes/ or scripts/ is in the embedded pack, when a data/*.json file, LICENSE, NOTICE or the font license is missing from it, or when a path under a Users folder is inside it. `scripts/check_private.sh <folder or file>` is the path check on its own. It does not search for the account name, because here the account name is also the author's name in NOTICE and About. `check_apk.sh` runs the same path check on everything inside the APK. It also fails when the activity is not resizable or the target SDK is below 35, and it prints the size by part.

## Look at the Windows build

```bash
bash tools/bench/win_drive.sh build/windows/CoasterPrairieTycoon.exe <output folder> timeline:front_door:15 shot:front_door
```

`tools/bench/win_drive.sh` takes the same lock as `scripts/gpu.sh` (only one window of Godot at a time), starts the exe in a window, runs the steps (timeline, screenshot, click, drag, wheel, wait) and closes it by its own process id. Steps are listed at the top of `tools/bench/win_drive.ps1`. It moves the real mouse, so leave the PC alone while it runs. The screenshot shows the window's drawn area. The lock is busy most of the day: set `LOCK_WAIT=1800` to wait longer.

## Install on the phone

Plug in the phone, unlock it and allow USB debugging. Exactly one ready phone must be connected.

```bash
scripts/install.sh
```

PowerShell: `powershell -ExecutionPolicy Bypass -File scripts\install.ps1`. It replaces an installed copy and keeps its save. `APK=<file> scripts/install.sh` installs another file. If adb says `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, the copy on the phone was signed by another key. Uninstall it (this deletes its save) and run again.

## Test everything

```bash
scripts/test_all.sh                 # the last commit (HEAD): the state a build comes from
scripts/test_all.sh --ref <ref>     # another commit, branch or tag
scripts/test_all.sh --worktree      # the working tree as it is now, for a try before committing
```

It copies the state with `git archive` into a temporary folder (no git command that changes anything), imports it there, and splits every `tests/**/test_*.gd` into eight parts of about equal time (the times of the last run are kept in `%LOCALAPPDATA%/Coaster Prairie Tycoon/test_times.txt`). Up to four workers run side by side through `scripts/cpu.sh`, as many as free memory allows (`--parts n` for fewer). Each worker keeps its cpu place and takes the next unrun part, so when one waits long for a place, the others take over its share. Each part runs in its own godot process with its own user data folder (it moves `APPDATA` for that process), so no two parts, and no other run, share a file in `user://`. Without that, three tests would: `test_tutorial.gd` (`user://dev/test_tutorial.json`), `test_track_design.gd` (`user://dev/design_defs_test` and `...2`) and every run that builds sounds without its own cache folder (`user://dev/cache/audio`). Everything else already uses a folder named after the process. Each part also starts with a cold sound cache, which is the clean state a test should see.

Measured on 2026-12-24 on the busy PC, 209 test files: 25 minutes with four workers. The same files one after another add up to about 56 minutes (the times the parts measured). The four parts of the first version waited up to 40 minutes for a cpu place on a busy day, which is why the parts are shared out as they are taken. Four workers used 1.0 to 1.7 GB of memory at once.

It checks each part against its own log, not against an exit code. It fails when a part printed no summary, ran no tests, timed out, crashed, showed a parse error, ran a different number of files than it was given, or when a test file that exists did not run. The end shows the files that exist, ran, passed, failed and did not run, the names of the failures, and the exit code: 0 only when all of it is true, 1 when a test failed or something did not run, 2 when it could not start. It deletes its copy (`--keep` keeps it).

`--only a,b` runs only the test folders you name (here a and b). The result then says "not a full run". It is for trying changes to the script, never for a build.

## Phone check

```bash
scripts/phone_check.sh --self-check            # no phone needed
scripts/phone_check.sh --label start           # install over the old copy, start, measure
scripts/phone_check.sh --measure-only --label busy_mid   # measure what is on screen now
```

The update only works when the new APK has the same package name and the same signing key as the copy on the phone. `phone_check.sh` reads the key of the installed APK (it pulls that one file) and of the new one, and stops without changing anything when they differ. It never uninstalls. It lists the save files by name and size (through run-as, which works because a debug build is debuggable) before and after the install and says whether they are unchanged. Then it starts the app, waits, and for the measure time reads the frame times (SurfaceFlinger), the memory (dumpsys meminfo) and this app's log lines only, and takes a screenshot. The script never starts the adb server (a server started by a script dies with it, and the phone then asks for approval again): run `adb start-server` yourself first, and it stops with that hint when the server is down. Frame times come three ways: `dumpsys SurfaceFlinger --latency` for the game layer (the `SurfaceView[...](BLAST)` one), `--timestats`, and the `coaster: frames ...` line a debug build prints every 10 s. Output goes to `build/phone/<date-time>-<label>/`. Nothing else is copied off the phone. The phone's serial number is not written to any file. What to measure and what counts as good: docs/bench/phone-plan.md.

## App icons

`godot --headless --path . --script res://tools/icon/make_icons.gd` redraws everything in icons/ from code.

## Benchmarks

`timeout 900 godot --headless --path . --script res://tools/bench/bench_sim.gd` writes a dated report to docs/bench/.

### First use and park opening

`tools/bench/first_use_bench.gd` opens parks and brings up every effect, panel and view once, and prints the frame times of the first use ("FU" lines). `tools/bench/first_use.sh [project folder] [exported exe]` runs it twice on a fresh user data folder (cold shader cache, then warm), runs the ten parks in a row for the memory, and times the start of an exe with win_drive. Windowed, so one at a time through the gpu lock, and a busy PC shows as spikes of 45 to 50 ms in every row (the idle rows give the floor; the FU CALIB line says how busy the PC was). A quit at once (`godot --headless --path . --quit`) must print no script errors: tests/app/test_quit_at_once.gd runs it (and tests/app/test_start.gd checks a tap before the load is done).

### Start of the app: ride packs, definitions, stand stills

- The 60 flat rides of the ride packs (src/models/rides/pack_a.gd to pack_j.gd) load when one of their rides is first built, not at the start. The table is `RideModels.PACK_OF` in src/models/rides/registry.gd (model id to pack key). The path of each pack is written once, in `Lazy.PATHS` in src/app/lazy.gd, and only lazy.gd loads it. A new ride in an existing pack is one line in `PACK_OF` plus its id in the pack's BUILDERS. A new pack file is one line in `Lazy.PATHS` (`&"<pack key>": "res://src/models/rides/<pack file>.gd",`) and one `PACK_OF` line per ride. tests/content/test_pack_table.gd fails when the table and the files disagree.
- `RideModels.warm(model_ids)` starts the background load of the packs those ids need and never waits. `Lazy.warm_next_pack()` asks for one more pack when the last one asked for has finished; call it on quiet frames. `Lazy.pack(key)` returns the pack script and waits once if it is still loading.
- The definition library (data/ into a DefLibrary) loads on a thread of its own, started in main.gd's `_ready`. The hand-over to the shell waits for it, so a tap on Play before that shows "Just a moment..." and is carried out at the hand-over, and the door keeps drawing all the while. `FrameLog` (debug builds) prints `coaster: long frame N ms at N ms` for every frame of 250 ms or more, including the gaps its 10 second line leaves out.
- `tools/bench/exe_taps.sh <debug exe> <output folder>` starts an exported debug exe in a window, taps Play and then the First Gates card, and prints the "coaster: " lines (front door, definitions, shell ready, play list, park opened, long frames). `tools/bench/stall_bench.gd` runs an empty scene, the front door and a park for 300 frames each and lists the frames over 33 ms: the empty scene stalls too on a busy PC, so read the door and park lines against it.

## Store texts and the game site

Everything is in docs/store/ (README.md there explains each file). The sources hold placeholders for the name, so they need no edit at a rename. Run from the repo root:

```bash
node tools/store/fill_name.js            # finished texts in build/store/ (name from project.godot, package from export_presets.cfg, repo from src/app/links.gd)
node tools/store/check_store.js          # the check; --text-only until the pictures exist
node tools/store/make_pages.js           # the finished site in build/store/pages, the whole content of the gh-pages branch
```

Add `--name="X" --package=a.b.c --repo=r` to any of them to try a name before the project files hold it (the check then only warns about src/app/links.gd). The site says "coming to Google Play" with no store link until `--play=live` is added to `fill_name.js`, `make_pages.js` and `check_store.js`. Do that on the day the app is live.

The owner publishes the site, never an agent. The repo is public first. Then the `gh-pages` branch holds exactly the files of `build/store/pages` (`.nojekyll`, `index.html`, `privacy-policy/index.html`) and nothing else, and Pages is set to that branch, folder /, as for the other games: `gh api -X POST repos/bartbasi/<repo>/pages -f "source[branch]=gh-pages" -f "source[path]=/"`. The privacy policy address for the store form is https://bartbasi.github.io/<repo>/privacy-policy/. The public repo's README.md is built from `build/store/README_public.md`.

## Renaming

To change the game's name, run from the repo root:

```bash
bash scripts/rename.sh "New Name"                  # dry run: lists every file and line it would change
bash scripts/rename.sh "New Name" --apply          # makes the changes
bash scripts/rename.sh "New Name" --keep-package   # same, but the package and the file names built from it stay
```

It changes: `config/name` in project.godot; the first header line of every `.gd`, `.gdshader`, `.sh`, `.ps1` and `.js` file; the name and the source address in NOTICE and README.md; the source address in `src/app/links.gd`; in export_presets.cfg the package (in every Android preset), the app name, the Windows product name and description and the output file names; and in scripts/, tools/ and this file the name as a word, the file names of the builds (`<name>-debug.apk`) and the exe name. The new file name is the new name in lower case without spaces, and the package becomes `io.github.bartbasi.<that>`. It never runs git, never renames a folder and never touches a key.

After the apply it lists what is left by hand. The list is this:

1. Run `godot --headless --path . --import` and the tests. `tests/project/` proves that the headers, NOTICE and the presets match the name.
2. The debug build prints log lines that start with `coaster: ` (src/app/frame_log.gd and others), and `scripts/phone_check.sh` and the bench scripts search for exactly that. Change both together or neither.
3. The key files need the new file name: copy `<old>-release.keystore` and `<old>-release-password.txt` in `%APPDATA%\Godot\keystores` to the new name, or run the release with `KEY_NAME=<old>`. The alias stays as it is: add an `alias: <alias>` line to the password file if it is not the new file name. The recorded certificate in `scripts/release_cert.sha256` stays the same, because the key is the same.
4. Saves follow the name or the package. See "Saves after a rename" below.
5. Rename the repo folder, update CLAUDE.md and docs/, run `node tools/store/fill_name.js` and `node tools/store/check_store.js` (the store sources use placeholders, so nothing in docs/store/ needs a hand edit), and set the app name in the store.
6. The package can never change once the app is on Google Play. Do the rename before the first upload. After it, use `--keep-package` and change only the shown name.

`bash scripts/check_release.sh` after the next release build proves the package, the version and the names agree everywhere.

The dry run also prints "Doubtful lines": lines that still hold the old name as a word and that the script did not change on its own. It leaves alone every word that means a roller coaster (a ride, "coaster types", "build a coaster") and every dated record (the dated reviews, soak runs, stop reports, bench reports, name research and the progress diary). Read that list and change what means the game by hand.

## Saves after a rename

Godot's `user://` folder is not the same place on the two systems.

- Android: `/data/data/<package>/files/`. A new package is a new app. It starts empty, and the old app and its saves stay where they are. `scripts/carry_saves.sh` copies them over for the debug builds (below). Players of a release build can not be helped this way, so the package must be final before the first upload.
- Windows: `%APPDATA%\Godot\app_userdata\<config/name>`. The folder is named after the project name, with spaces kept, so a rename starts with an empty folder and the old folder stays untouched. Nothing deletes it. A player who has the old build keeps the old saves in the old folder. To carry them over, copy the files of the old folder into the new one (the same layout, nothing to convert). Nothing is released for Windows yet, so only the dev PC is affected. To make the folder independent of the name from now on, set `application/config/use_custom_user_dir=true` and `application/config/custom_user_dir_name="<fixed name>"` in project.godot. That is the lead's file, and the choice is a one time one: setting it later has the same effect as a rename.

```bash
bash scripts/carry_saves.sh <old package> <new package>          # dry run: lists what would be copied
bash scripts/carry_saves.sh <old package> <new package> --go     # copies the old app's files folder
```

It needs exactly one ready phone, both debug apps installed and each started once (run-as works only for debuggable apps), and an adb server that already runs. It refuses when the new app already holds files with the same names (add `--overwrite` to replace those), copies with tar through a file on this PC and `/data/local/tmp`, then compares the md5 and path list of the old and the new side. It never deletes, moves or edits anything in the old app. The only thing it removes is its own temporary tar. It prints no serial number.

## The public tree

```bash
bash scripts/public_tree.sh <folder>                 # from HEAD, into a new folder outside the repo
bash scripts/public_tree.sh <folder> --ref <commit>
bash scripts/public_tree.sh <folder> --no-engine     # greps only, no import and no tests
```

It writes the committed files of a commit into the folder, drops what must stay out of a public repo, and proves the result. The lists are at the top of the script. What stays out: the working records (kickoff text, stop reports, name research, progress diary, decisions log, reviews, agent files), raw logs, bench logs, soak runs (the README stays), the pictures of docs/ except a few small ones, every key and signing file, build output and local settings. docs/store is dropped too, except the privacy policy: its CLAUDE_public.md and README_public.md are filled in by `node tools/store/fill_name.js` and become CLAUDE.md and README.md of the public tree. The proof: none of those is present, no file over 600 KB, no path into a user folder, no mail address but bartbasi@gmail.com and noreply@anthropic.com, no phone serial, no key text, no leftover placeholder, no diary words (a list at the top of the script), no markdown link to a file that is not in the tree (other missing paths are listed), then the import, tests/project and the open check in the folder. Make the public repo from that folder with one fresh commit. Do not push the history of the working repo: it holds the working records.
