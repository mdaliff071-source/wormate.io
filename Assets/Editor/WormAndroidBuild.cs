#if UNITY_EDITOR
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;
using UnityEngine.Rendering;

public sealed class WormAndroidGraphicsSetup : IPreprocessBuildWithReport
{
    public int callbackOrder => -1000;

    public void OnPreprocessBuild(BuildReport report)
    {
        if (report.summary.platform != BuildTarget.Android) return;
        PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
        PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { GraphicsDeviceType.OpenGLES2 });
        Debug.Log("Android graphics API locked to OpenGL ES 2.0.");
    }
}

public static class WormAndroidBuild
{
    private const string AppId = "com.originalstudio.wormateio";
    private const string AppName = "wormate.io";
    private const string OutputPath = "Builds/Android/wormate.io.apk";

    [MenuItem("Worm Arena/Build Android ARMv7 GLES2 APK")]
    public static void BuildApk()
    {
        ConfigureAndroid();
        string[] scenes = EditorBuildSettings.scenes
            .Where(scene => scene.enabled && !string.IsNullOrEmpty(scene.path))
            .Select(scene => scene.path).ToArray();
        if (scenes.Length == 0)
            throw new BuildFailedException("No enabled scenes found in Build Settings.");
        foreach (string scene in scenes)
            if (!File.Exists(scene)) throw new BuildFailedException("Build scene is missing: " + scene);
        Directory.CreateDirectory(Path.GetDirectoryName(OutputPath));
        var options = new BuildPlayerOptions {
            scenes = scenes, locationPathName = OutputPath,
            target = BuildTarget.Android, options = BuildOptions.None
        };
        BuildReport report = BuildPipeline.BuildPlayer(options);
        if (report.summary.result != BuildResult.Succeeded)
            throw new BuildFailedException("Android build failed: " + report.summary.result);
        Debug.Log("APK created: " + Path.GetFullPath(OutputPath) + " | Size: " + report.summary.totalSize + " bytes");
    }

    public static void BuildFromCommandLine()
    {
        try { BuildApk(); }
        catch (Exception exception) { Debug.LogException(exception); EditorApplication.Exit(1); return; }
        EditorApplication.Exit(0);
    }

    private static void ConfigureAndroid()
    {
        if (!EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android))
            throw new BuildFailedException("Could not switch to Android. Install Android Build Support.");
        EditorUserBuildSettings.buildAppBundle = false;
        EditorUserBuildSettings.development = false;
        PlayerSettings.productName = AppName;
        PlayerSettings.companyName = "OriginalStudio";
        PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android, AppId);
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
        PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel23;
        PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevel32;
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARMv7;
        PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
        PlayerSettings.SetManagedStrippingLevel(NamedBuildTarget.Android, ManagedStrippingLevel.Medium);
        PlayerSettings.Android.useCustomKeystore = false;
        PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
        PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { GraphicsDeviceType.OpenGLES2 });
    }
}
#endif
