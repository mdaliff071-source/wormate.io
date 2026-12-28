# Android APK export

This repository includes an Editor build command for the intended Android target.

## Required Unity installation
- Unity 2022.3 LTS.
- Android Build Support, Android SDK & NDK Tools, and OpenJDK modules installed through Unity Hub.
- A desktop/CI environment capable of running Unity Editor. Unity Editor is not available in a phone-only Termux environment.

## Build inside Unity
1. Open the repository folder in Unity Hub.
2. Wait for import and resolve any Console errors first.
3. Select **Worm Arena > Build Android ARMv7 APK**.
4. The script configures Android, IL2CPP + ARMv7, package ID `com.originalstudio.wormateio`, app name `wormate.io`, landscape orientation, min API 23 and target API 32.
5. On success, the APK is written to `Builds/Android/wormate.io.apk`.

## Command-line build
On a desktop/CI machine with Unity Editor, Android modules and a valid Unity license, run:

    Unity -batchmode -quit -projectPath /path/to/wormate.io -executeMethod WormAndroidBuild.BuildFromCommandLine -logFile -

The script exits with a non-zero code when the build fails.

## Verification
Adding this script does not mean an APK has been built. The project still needs a real Unity Editor import/compile, a successful Android build, and a device test. This chat environment cannot run Unity Editor or produce a verified APK.
