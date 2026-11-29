#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="${1:?Isolated work directory}"
destination="${2:?Asset output directory}"
pin=61054367896ada03694f71591fdbacedb05a5e76
xvfb="${XVFB_BIN:-$root/tools/local/xvfb/usr/bin/Xvfb}"
display_no="${V92_MCP_DISPLAY:-:97}"
port="${V92_MCP_PORT:-19876}"
mkdir -p "$work/source" "$work/home"
if [[ ! -f "$work/source/addon.py" ]]; then
    curl -fsSL "https://codeload.github.com/ahujasid/blender-mcp/tar.gz/$pin" |
        tar -xz -C "$work/source" --strip-components=1
fi
printf '%s  %s\n' 93d681c39481c39a4b26b0cc02c59790f7dc6c1b3feb5ae2682ec85cc3a71f85 "$work/source/addon.py" | sha256sum -c
if [[ ! -x "$work/environment/bin/mcp-for-blender" ]]; then
    UV_CACHE_DIR="$work/cache" uv venv "$work/environment"
    UV_CACHE_DIR="$work/cache" uv pip install --python "$work/environment/bin/python" "$work/source" 'mcp==1.30.0' 'httpx==0.29.0'
fi
cat > "$work/start-local.py" <<'PY'
from pathlib import Path
import os
import sys
import bpy
sys.path.insert(0,str(Path(__file__).parent/"source"))
import addon
addon.register()
bpy.types._v92_local_asset_server = addon.BlenderMCPServer(host="127.0.0.1", port=int(os.environ["V92_MCP_PORT"]))
bpy.types._v92_local_asset_server.start()
PY
"$xvfb" "$display_no" -screen 0 1200x800x24 -nolisten tcp >"$work/xvfb.log" 2>&1 &
display_pid=$!
env -i HOME="$work/home" PATH=/usr/local/bin:/usr/bin:/bin DISPLAY="$display_no" V92_MCP_PORT="$port" \
    blender -t 3 --factory-startup --disable-autoexec --python "$work/start-local.py" >"$work/blender.log" 2>&1 &
blender_pid=$!
trap 'kill "$blender_pid" "$display_pid" 2>/dev/null || true' EXIT
python3 - "$port" <<'PY'
import socket
import sys
import time
for attempt in range(30):
    try:
        with socket.create_connection(("127.0.0.1",int(sys.argv[1])),.5): break
    except OSError:
        time.sleep(1)
else:
    raise SystemExit("Blender MCP listener unavailable")
PY
"$work/environment/bin/python" "$root/tools/run_v92_blender_mcp.py" "$work/environment/bin/mcp-for-blender" "$work/home" "$destination" --port "$port" --asset "${3:-swfc}"
