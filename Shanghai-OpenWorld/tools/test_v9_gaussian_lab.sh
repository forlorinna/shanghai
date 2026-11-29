#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
lab="${1:?Path to an empty Godot lab folder}"
output="${2:?Path for screenshots}"
commit=c22024b33a24e06d8629c654825fabd0485b2dba
mkdir -p "$lab" "$output"
curl -fsSL "https://codeload.github.com/ReconWorldLab/godot-gaussian-splatting/tar.gz/$commit" |
    tar -xz -C "$lab" --strip-components=1
curl -fsSL "https://raw.githubusercontent.com/marcelpadilla/splats/data-2026-08-11/data/plant/plant.splat" -o "$lab/plant.splat"
(cd "$lab" && printf '%s  plant.splat\n' ce9d490b18f16d6730d832227bf541431b8b1a5d167c5a3fe89af4f324c0d8fd | sha256sum -c)
cp "$root/tools/v9_gaussian_lab.gd.in" "$lab/lab.gd"
cat >"$lab/project.godot" <<'GODOT'
config_version=5

[application]
config/name="Shanghai V9 GDGS sample"

[editor_plugins]
enabled=PackedStringArray("res://addons/gdgs/plugin.cfg")

[rendering]
renderer/rendering_method="gl_compatibility"

[gdgs]
rendering/backend=2
GODOT
export XDG_DATA_HOME="$lab/user" XDG_CONFIG_HOME="$lab/user" XDG_CACHE_HOME="$lab/user"
godot --path "$lab" --headless --editor --import --quit
godot --path "$lab" --rendering-method gl_compatibility --audio-driver Dummy --resolution 720x540 --script res://lab.gd -- "$output"
