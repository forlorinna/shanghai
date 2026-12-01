#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 3 ]]; then
    printf '%s\n' 'Usage: build_v10_preview.sh GODOT_PROJECT VERIFIED_V7_SHELL OUTPUT_APK' >&2
    exit 2
fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
project="$(cd "$1" && pwd)"
shell="$(realpath "$2")"
output="$(realpath -m "$3")"
sdk="${ANDROID_SDK_ROOT:-$root/tools/android-sdk}"
export JAVA_HOME="${JAVA_HOME:-$root/tools/local/jdk17}"
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-$sdk/build-tools/36.0.0}"
signing="${SHANGHAI_SIGNING_DIR:-$root/tools/signing}"
original="$(keytool -exportcert -keystore "$signing/shanghai-release.p12" \
    -storepass:file "$signing/password" -alias shanghai-release | sha256sum | cut -d' ' -f1)"
version_code="$(sed -n 's/^version\/code=//p' "$root/export_presets.cfg" | head -1)"
[[ "$original" == "$(<"$root/docs/android-release-certificate.sha256")" ]]
[[ -f "$project/project.godot" && ! -f "$project/override.cfg" ]]
if [[ "$version_code" -ge 24 ]]; then
    revision="${SHANGHAI_BUILD_COMMIT:?Specify the Git commit being built}"
    python3 "$root/tools/stamp_v10_build.py" "$project" "$revision" "$version_code" 9.2.4
fi
mkdir -p "$(dirname "$output")"
mkdir -p "${SHANGHAI_APK_SCRATCH_ROOT:-$(dirname "$output")}"
work="$(mktemp -d "${SHANGHAI_APK_SCRATCH_ROOT:-$(dirname "$output")}/.preview-build-XXXXXX")"
scratch="$work/export-scratch"
mkdir "$scratch"
if [[ "${SHANGHAI_APK_ISOLATED_TMP:-0}" != 1 ]]; then
    trap 'rm -f "$work/export.apk" "$work/compat.apk" "$work/aligned.apk"; rmdir "$scratch" "$work" 2>/dev/null || true' EXIT
fi
export TMPDIR="$scratch"
godot_version="$("$project/tools/godot.sh" --version | cut -d. -f1-4)"
template="$project/tools/local/xdg/data/godot/export_templates/$godot_version/android_release.apk"
"$project/tools/godot.sh" --headless --editor --import
"$project/tools/godot.sh" --headless --check-only --script res://scripts/main.gd
# Godot Android 4.7 also creates hardcoded /tmp APKs. Keep that process on
# the chosen build filesystem when an unprivileged mount namespace is available.
if [[ "${SHANGHAI_APK_ISOLATED_TMP:-0}" != 1 ]] && command -v bwrap >/dev/null && bwrap --bind / / --bind "$scratch" /tmp -- true 2>/dev/null; then
    bwrap --bind / / --bind "$scratch" /tmp -- "$project/tools/godot.sh" --headless --export-release Android "$work/export.apk"
else
    "$project/tools/godot.sh" --headless --export-release Android "$work/export.apk"
fi
shell_policy=()
if [[ "${SHANGHAI_PRESERVE_V7_POLICY:-0}" == 1 ]]; then
    shell_policy+=(--preserve-v7-policy)
fi
python3 "$root/tools/repack_android_compat.py" "$shell" "$work/export.apk" "$work/compat.apk" \
    --version-code "$version_code" --template "$template" "${shell_policy[@]}"
rm "$work/export.apk"
"$ANDROID_BUILD_TOOLS/zipalign" -f -P 16 4 "$work/compat.apk" "$work/aligned.apk"
rm "$work/compat.apk"
"$ANDROID_BUILD_TOOLS/apksigner" sign --ks "$signing/shanghai-release.p12" --ks-key-alias shanghai-release \
    --ks-pass "file:$signing/password" --v1-signing-enabled true --v4-signing-enabled false \
    --out "$output" "$work/aligned.apk"
rm "$work/aligned.apk"
python3 "$root/tools/verify_apk.py" "$output" --compat --integrated --preview "${shell_policy[@]}"
if [[ -n "${APKANALYZER:-}" ]]; then
    "$APKANALYZER" manifest print "$output" > "$(dirname "$output")/manifest.xml"
fi
(cd "$(dirname "$output")" && sha256sum "$(basename "$output")" > SHA256SUMS)
