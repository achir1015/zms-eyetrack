#!/usr/bin/env bash
# 匯出 Android APK（arm64，已簽章）→ ../build/release/ZMSEyeTrack-Android.apk
# 金鑰在專案外 ../keystore/zmseyetrack.jks（不進 git）
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$(cd .. && pwd)"
GODOT="/e/從零建置 Godot 賽車遊戲/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$ROOT/keystore/zmseyetrack.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=zmseyetrack
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
mkdir -p "$ROOT/build/release"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Android" "$ROOT/build/ZMSEyeTrack-Android.apk" > "$ROOT/build/android-export.log" 2>&1 || true
grep -E "ERROR|WARN" "$ROOT/build/android-export.log" | tail -20 || true
cp "$ROOT/build/ZMSEyeTrack-Android.apk" "$ROOT/build/release/ZMSEyeTrack-Android.apk"
ls -la "$ROOT/build/release/ZMSEyeTrack-Android.apk"
