#!/usr/bin/env bash
# Exercise the package manager with the official APK while preserving existing saves.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
apk="${1:?Path to the signed APK}"
logdir="${2:?Output directory}"
sdk="${ANDROID_SDK_ROOT:-$root/tools/android-sdk}"
adb="$sdk/platform-tools/adb"
package=com.shanghai.openworld
mkdir -p "$logdir"
"$adb" devices -l | tee "$logdir/devices.txt"
if ! "$adb" get-state >"$logdir/state.txt" 2>"$logdir/state-error.txt"; then
    printf '%s\n' "BLOCKED: no unique usable ADB target. For multiple devices, set ANDROID_SERIAL."
    exit 2
fi
"$adb" shell getprop >"$logdir/properties.txt"
abis="$("$adb" shell getprop ro.product.cpu.abilist | tr -d '\r')"
if ! [[ ",$abis," == *,arm64-v8a,* ]]; then
    printf 'BLOCKED: this target does not report arm64-v8a support (%s)\n' "$abis"
    exit 2
fi
"$adb" shell pm path "$package" >"$logdir/before.txt" 2>&1 || true
if ! "$adb" install -r "$apk" >"$logdir/install.txt" 2>&1; then
    cat "$logdir/install.txt"
    "$adb" logcat -d -s PackageManager PackageInstaller PackageInstallerSession AndroidRuntime >"$logdir/package-log.txt"
    exit 1
fi
"$adb" shell pm path "$package" | tee "$logdir/installed-path.txt"
"$adb" shell dumpsys package "$package" >"$logdir/package.txt"
"$adb" shell am force-stop "$package"
"$adb" shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$package" |
    tee "$logdir/launch.txt"
rg -q '^Status: ok' "$logdir/launch.txt"
"$adb" exec-out screencap -p >"$logdir/first-screen.png"
"$adb" logcat -d -s PackageManager AndroidRuntime godot >"$logdir/runtime-log.txt"
