#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
mkdir -p builds/reality-v7/web
tools/godot.sh --headless --editor --import
tools/godot.sh --headless --export-release Web "$root/builds/reality-v7/web/index.html"
python3 tools/finalize_web.py builds/reality-v7/web
(cd builds/reality-v7/web && zip -q -9 "$root/builds/reality-v7/Shanghai-Skyline-V7.0-web.zip" index.*)
unzip -tq "$root/builds/reality-v7/Shanghai-Skyline-V7.0-web.zip"
