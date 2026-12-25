# Building & Installing the Android APK (v2.0.0)

## Verified Build Environment
- **Engine:** Godot Engine `4.8.stable` (`/home/antigravity/.local/bin/godot4`)
- **Export Templates:** Godot 4.8 Android Templates (`4.8.stable`)
- **Android SDK:** `/opt/android-sdk` (`build-tools;36.1.0`, `platforms;android-35`, `platform-tools`)
- **JDK:** OpenJDK 21 (`/usr/lib/jvm/java-21-openjdk-amd64`)
- **Signing Keystore:** `/home/antigravity/.android/debug.keystore`

## Export Release ARM64 APK
Note: `export_presets.cfg` excludes `tests/*,docs/*,build/*,releases/*` so pre-archived APKs and screenshots are not packed inside `.pck`.

```bash
godot4 --headless --import --path /home/antigravity/cricket-universe --quit
godot4 --headless --path /home/antigravity/cricket-universe --export-release "Android" build/android/cricket-universe-v2.0-arm64.apk
```

## Verify Signature & Manifest
```bash
/opt/android-sdk/build-tools/36.1.0/apksigner verify --verbose build/android/cricket-universe-v2.0-arm64.apk
/opt/android-sdk/build-tools/36.1.0/aapt2 dump badging build/android/cricket-universe-v2.0-arm64.apk
```

## Install via USB / ADB
```bash
adb install -r build/android/cricket-universe-v2.0-arm64.apk
```

## Production Play Store Signing
Replace `keystore/release`, `keystore/release_user`, and `keystore/release_password` in `export_presets.cfg` (or build an `.aab` with `gradle_build/use_gradle_build=true`) using your private upload keystore prior to Google Play Store submission.
