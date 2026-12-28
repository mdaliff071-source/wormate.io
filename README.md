# wormate.io — Unity Android project

An original 2D offline arena-worm game prototype made with Unity and C#. It uses broad genre mechanics with original runtime-generated visuals; it does not copy Wormate.io proprietary assets or code.

## Target
- Unity 2022.3 LTS
- Android ARMv7 (armeabi-v7a) target
- Landscape gameplay
- App display name: `wormate.io`
- Intended APK filename: `wormate.io.apk`

## Current offline prototype
- Startup menu with a Play button
- Skin selection screen with six color skins and a second Play button
- Offline arena with one player and five roaming bots
- Touch steering and boost area
- Food pickup and body growth
- Camera follow and arena boundary

## Open and test
1. Open this repository folder in Unity Hub with Unity 2022.3 LTS.
2. Install Android Build Support, Android SDK/NDK tools, and OpenJDK through Unity Hub.
3. Open `Assets/Scenes/OfflineGame.unity` and enter Play Mode.
4. Test the menu -> skin selection -> offline match flow before making an Android build.

The startup flow and arena are created by `OfflineGameBootstrap.cs` at runtime, so the scene can remain minimal.

## Android export
See [ANDROID_BUILD.md](ANDROID_BUILD.md). In Unity Editor, use **Worm Arena > Build Android ARMv7 APK**. The export script targets `Builds/Android/wormate.io.apk` with IL2CPP and ARMv7.

## Verification status
The source files and build-scene configuration have been committed to GitHub. Unity Editor compilation, device testing, and the Android APK build have **not** yet been run in this environment. No verified APK is included yet. The APK should only be marked ready after a successful Unity build and a real device test.

## Next work
1. Compile and fix any Unity Editor errors.
2. Improve bot behaviour, visuals, HUD, scoring, and collision testing.
3. Add original app icons and polish the Android build.
4. Verify the ARMv7 APK on a compatible Android device.
5. Add online multiplayer only after the offline game is stable.
