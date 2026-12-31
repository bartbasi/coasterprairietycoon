# Coaster Prairie Tycoon

Coaster Prairie Tycoon is a theme park game for Android phones and Windows PCs. You lay out paths, rides and stalls, build roller coasters piece by piece, and run the park's money, guests and staff. It has 38 kinds of roller coaster, 78 ready made coasters, 95 other rides, 27 stalls, shops and facilities, 176 pieces of scenery, a campaign of 20 parks, a sandbox, a scenario editor and a track designer. It is free and works fully offline, with no ads, no accounts, no purchases and no tracking. It asks for no Android permissions.

Status: version 1.0 is not on Google Play yet. It is coming.

- Game site: https://bartbasi.github.io/coasterprairietycoon/
- Privacy policy: https://bartbasi.github.io/coasterprairietycoon/privacy-policy/
- More games from the same maker: https://freeplayinc.org/

The standing rules are in [CLAUDE.md](CLAUDE.md), the game design is in [docs/DESIGN.md](docs/DESIGN.md) and the design of the code is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

It was made and tried on one phone, a Samsung Galaxy Z Fold5. On older or lower end phones it may run slowly. Feedback is welcome: use Send feedback in the About screen, or write to bartbasi@gmail.com.

## Engine

Godot 4.7.2 stable (`4.7.2.stable.official.ed1daf0bf`), the standard build, not .NET. Mobile renderer, a true 3D scene seen through an orthographic camera. All code is statically typed GDScript. There are no addons. Every model, animation, texture, sound and piece of music is made in code in this repo. The only files made by others are the GPL text and the Outfit font with its license.

## Running the tests

From the repo root, in Bash:

```bash
godot --headless --path . --import                            # build the class cache (fresh clone, or after adding a class_name)
godot --headless --path . --quit                              # project opens and runs
godot --headless --path . --script res://tests/run_tests.gd   # all tests; exit code 0 means every test passed
```

Add `-- --only=sim,track` to the last command to run only those folders under `tests/`.

## Setting up a fresh Windows machine

1. Install Godot 4.7.2 stable (standard build) and put `godot` on PATH. From Bash it returns real exit codes. In PowerShell it only waits and returns an exit code when its output is piped.
2. Install JDK 17 (Temurin) and the Android SDK, with platform-tools and build-tools.
3. In Godot, install the 4.7.2 export templates (they go in `%APPDATA%\Godot\export_templates\4.7.2.stable`). The Windows build needs the Windows templates as well as the Android ones.
4. In Godot's editor settings, set the Android SDK path and a debug keystore. Keep keystores outside the repo, for example in `%APPDATA%\Godot\keystores\`.

## Building and installing

See [docs/release.md](docs/release.md). In short, from Git Bash: `scripts/build.sh` builds the debug APK, `scripts/check_apk.sh` checks it, and `scripts/install.sh` installs it on the phone connected by USB. The release files are signed with a key that is kept outside this repository.

## What the export contains

The game's scenes, scripts and data, plus `LICENSE`, `NOTICE` and the font license `src/theme/fonts/OFL.txt` as plain files. Tests, tools, docs, prototypes and scripts are left out. The app requests no Android permissions.

## Support

Coaster Prairie Tycoon is free, with no ads and no tracking, and it always will be. If you'd like to support more games like it, you can [buy me a coffee](https://buymeacoffee.com/playinc). Never expected, always appreciated.

## License

Copyright 2026 Play, Inc.

Coaster Prairie Tycoon is free software under the GNU General Public License, version 3, with three additional terms under section 7 of that license. They cover all of Coaster Prairie Tycoon: its code, shaders, visuals, icons, sounds and documents.

1. Author attribution, 7(b): any work based on Coaster Prairie Tycoon, in whole or in part, keeps the attribution "Based on Coaster Prairie Tycoon, designed and written by Bart Basi, with assistance from Claude. Copyright 2026 Play, Inc." in its source code (by keeping the NOTICE file or its full text) and, if it has a user interface, among the legal notices it shows, such as an About screen.
2. Marking modified versions, 7(c) and 7(d): a modified version is marked as changed from the original and is not presented as the original Coaster Prairie Tycoon. Beyond the attribution in term 1, it may not use the names Play, Inc. or Bart Basi to promote it or to suggest that they made or endorsed it.
3. Name and icon, 7(c) and 7(e): the license grants no trademark rights to the name Coaster Prairie Tycoon or to the Coaster Prairie Tycoon icon. A modified version you distribute uses its own name and icon instead. Saying it is "based on Coaster Prairie Tycoon" is allowed, and term 1 requires it.

The full license text is in [LICENSE](LICENSE). The additional terms, in their exact wording, are in [NOTICE](NOTICE). Both ship inside the app and can be read in its About screen. Every source file starts with a two line notice pointing to LICENSE and NOTICE; please keep it.

Parts made by others have their own licenses:

- The Godot Engine is under the MIT license. The About screen shows the engine's license and the notices for the parts it includes.
- On Android, the Godot Engine's Android build adds the AndroidX libraries, the Kotlin standard library, kotlinx.coroutines, the JetBrains Java Annotations, the JSpecify annotations and Guava's ListenableFuture, all under the Apache License, version 2.0, and LLVM libc++, under the Apache License, version 2.0, with LLVM exceptions.
- The Outfit font is under the SIL Open Font License, version 1.1. Its license is in [src/theme/fonts/OFL.txt](src/theme/fonts/OFL.txt).
