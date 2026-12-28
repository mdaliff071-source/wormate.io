# wormate.io — Godot phone-first port

This branch adds a Godot 4.3.3 project intended for Android ARMv7 and low-memory devices.

## Included prototype
- Landscape startup menu and skin selection.
- Offline arena with five bots.
- Food collection, score and length growth.
- Touch steering and a boost button.
- Procedurally drawn arena, food and worms; no external image assets required.

## Build
The GitHub Actions workflow `.github/workflows/godot-android.yml` exports a debug APK named `wormate.io.apk`. It is designed to run on GitHub-hosted runners so no desktop editor is needed on the phone.

## Verification
The source has been added, but the Godot export has not yet been run. Do not treat an APK as ready until the workflow completes and the artifact is downloaded and tested on an ARMv7 Android device.
