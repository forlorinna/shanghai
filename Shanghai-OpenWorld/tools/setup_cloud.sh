#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
printf 'CPU cores %s\n' "$(nproc)"
lscpu | awk -F: '/^Model name/{print "CPU"$2}'
free -h
df -h .
uname -a
if [[ -d /dev/dri ]]; then ls -l /dev/dri; else printf 'No hardware render node\n'; fi
tools/godot.sh --version
blender --version | head -n1
"${JAVA_HOME:-$root/tools/local/jdk17}/bin/java" -version
"${ANDROID_SDK_ROOT:-$root/tools/android-sdk}/build-tools/36.0.0/aapt" version
for tool in python3 curl unzip; do command -v "$tool"; done
PYTHONPATH="$root/tools/local${PYTHONPATH:+:$PYTHONPATH}" python3 -c 'import PIL, numpy, shapely; print("Pillow",PIL.__version__,"NumPy",numpy.__version__,"Shapely",shapely.__version__)'
if [[ "${1:-}" == "--fetch-meshoptimizer" ]]; then
    bin="$root/tools/local/meshoptimizer"
    mkdir -p "$bin"
    work="$(mktemp -d "$root/tools/.tmp-meshopt-XXXXXX")"
    trap 'rm -rf "$work"' EXIT
    curl -fLsS --max-time 60 https://github.com/zeux/meshoptimizer/releases/download/v0.25/gltfpack-ubuntu.zip -o "$work/gltfpack.zip"
    unzip -p "$work/gltfpack.zip" gltfpack > "$bin/gltfpack"
    chmod 755 "$bin/gltfpack"
fi
