# wormate.io — Unity Android project

An original 2D arena snake game project built with Unity and C#. It uses genre-level mechanics (steering, food, growth, camera follow) and original visuals/code; it does not copy Wormate.io proprietary assets.

## Project target
- Unity 2022.3 LTS
- Android, ARMv7 (armeabi-v7a) compatibility target
- Portrait/landscape layout will be finalized after the first device test
- Android package display name: `wormate.io`
- Expected APK filename: `wormate.io.apk`

## Open in Unity
Open this repository folder in Unity Hub using Unity 2022.3 LTS. Install the Android Build Support module (SDK/NDK + OpenJDK) in Unity Hub before building.

## Current milestone
This initial commit contains the Unity project settings baseline and the first gameplay scripts. A verified APK is not included yet; an APK can only be claimed after a Unity Android build has actually completed and been tested.

## Planned work
1. Playable local snake, food pickup, growth and camera follow.
2. Main menu, loading flow, skins and HUD.
3. Arena bounds, bots and leaderboard.
4. WebSocket multiplayer server integration.
5. Android icon, adaptive icon and ARMv7 APK verification.
