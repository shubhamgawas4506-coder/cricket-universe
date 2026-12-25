# Building & Installing the Android APK

## Prerequisites Verified in Environment
- **Engine:** Godot Engine `4.8.stable` (`/home/antigravity/.local/bin/godot4`)
- **Export Templates:** Godot 4.8 Android Templates (`android_debug.apk`, `android_release.apk`)
- **Android SDK:** `/opt/android-sdk` (`build-tools;36.1.0`, `platforms;android-35`, `platform-tools`)
- **JDK:** OpenJDK 21 (`/usr/lib/jvm/java-21-openjdk-amd64`)
- **Signing Keystore:** `/home/antigravity/.android/debug.keystore`

## Build Release APK (ARM64)
```bash
godot4 --headless --import --path /home/antigravity/cricket-universe
godot4 --headless --path /home/antigravity/cricket-universe --export-release "Android" build/android/cricket-universe-v1.0-arm64.apk
```

## Verify APK Signature & Manifest
```bash
/opt/android-sdk/build-tools/36.1.0/apksigner verify --verbose build/android/cricket-universe-v1.0-arm64.apk
/opt/android-sdk/build-tools/36.1.0/aapt2 dump badging build/android/cricket-universe-v1.0-arm64.apk
```

## Install on Android Device via USB / ADB
```bash
adb install -r build/android/cricket-universe-v1.0-arm64.apk
```

## Switching to Production Play Store Keystore
Replace `keystore/release`, `keystore/release_user`, and `keystore/release_password` in `export_presets.cfg` with your own Play Store upload keystore before publishing externally.
