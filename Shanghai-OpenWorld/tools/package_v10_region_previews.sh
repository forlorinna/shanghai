#!/usr/bin/env bash
set -euo pipefail
if [[ $# != 2 ]]; then
    printf '%s\n' 'Usage: package_v10_region_previews.sh GODOT_PROJECT OUTPUT_DIRECTORY' >&2
    exit 2
fi
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
project="$(cd "$1" && pwd)"
output="$(realpath -m "$2")"
signing="${SHANGHAI_SIGNING_DIR:-$root/tools/signing}"
mkdir -p "$output"
work="$(mktemp -d "$output/.region-pack-XXXXXX")"
trap 'rm -f "$work/pudong-a003.pck" "$work/bund-b018.pck"; rmdir "$work"' EXIT
base_build="$(sed -n 's/^version\/code=//p' "$project/export_presets.cfg" | head -1)"
binding=()
if [[ "$base_build" -ge 24 ]]; then
    binding=(--base-build "$base_build")
fi
for item in 'pudong-a003 0_0' 'bund-b018 -5_-2'; do
    read -r name tile <<< "$item"
    "$project/tools/godot.sh" --headless --script res://tools/package_offline_region.gd -- "$name" "$work/$name.pck" "$tile"
    python3 "$root/tools/sign_offline_region.py" "$work/$name.pck" "$output/$name.shpak" \
        --region "$name" --tile="$tile" --revision "$((base_build >= 24 ? 2 : 1))" "${binding[@]}" \
        --public-key "$root/assets/licenses/offline-region-public-key.pem.txt" \
        --key "$signing/shanghai-release.p12" --password-file "$signing/password"
done
(cd "$output" && sha256sum pudong-a003.shpak bund-b018.shpak > REGION_SHA256SUMS)
