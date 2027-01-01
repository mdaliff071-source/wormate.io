# Wormate.io — Android Worm Arena Game

Wormate.io is an original 2D worm arena game project for Android. This repository contains the Godot 3 project source, Android ARMv7 build configuration, and game resources.

**Latest release:** [Wormate.io v0.1.0 — Download Android APK](https://github.com/mdaliff071-source/wormate.io/releases/tag/0.1.0)

## Android download

Download **`wormate.io.apk`** from the [GitHub Releases page](https://github.com/mdaliff071-source/wormate.io/releases/latest).

- Package format: Android APK
- Architecture: ARMv7 / armeabi-v7a (32-bit)
- Minimum target: Android 7.0+
- Engine: Godot 3.5.3
- Renderer: GLES2
- Display: Landscape

The APK is intended for compatible 32-bit ARM Android devices. Android may display a security confirmation when installing an app downloaded outside the Play Store.

## Project features and status

- 2D worm arena gameplay prototype
- Touch-oriented Android game
- Food collection and growth mechanics
- Game resources bundled inside the APK
- Initial online connection support through a WebSocket worker
- Android ARMv7 build workflow using GitHub Actions

This is an early testing release. Gameplay, multiplayer synchronization, compatibility, and performance may still need improvements. Online connection support does not mean the server currently provides authoritative game physics.

## Build from source

- Engine: Godot 3.5.3
- Renderer: GLES2
- Android architecture: ARMv7 / armeabi-v7a
- GitHub Actions workflow: [godot-android.yml](.github/workflows/godot-android.yml)

The Android APK is built by the repository's GitHub Actions workflow on the `godot3-gles2` branch.

## Online service

The game uses a WebSocket worker for online room and player connection messages:

- Worker repository: [wormate-controller](https://github.com/mdaliff071-source/wormate-controller)
- Worker endpoint: https://wormate-controller.mdaliff071.workers.dev

## Releases

See [all Wormate.io releases](https://github.com/mdaliff071-source/wormate.io/releases).

## Feedback

Please report bugs or compatibility issues through [GitHub Issues](https://github.com/mdaliff071-source/wormate.io/issues).
