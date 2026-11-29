#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/shanghai-offline-test.XXXXXX")"
trap 'find "$work" -type f -delete && rmdir "$work/installed" "$work" 2>/dev/null || true' EXIT
"$root/tools/godot.sh" --headless --script res://tests/offline_regions.gd -- pack "$work"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$work/test-key.pem" 2>/dev/null
openssl pkey -in "$work/test-key.pem" -pubout -out "$work/test-pub.pem"
for row in "one 1" "two 2"; do
  read -r name revision <<< "$row"
  python3 "$root/tools/sign_offline_region.py" "$work/good.pck" "$work/$name.shpak" --region devtest --revision "$revision" --key "$work/test-key.pem" --public-key "$work/test-pub.pem" --tiles 0_0
done
if python3 "$root/tools/sign_offline_region.py" "$work/outside.pck" "$work/rejected.shpak" --region devtest --revision 1 --key "$work/test-key.pem" --public-key "$work/test-pub.pem" --tiles 0_0 >"$work/signer-rejection.txt" 2>&1; then
    exit 1
fi
python3 - "$work" <<'PY'
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import sys
d=Path(sys.argv[1])
b=bytearray((d/"one.shpak").read_bytes())
body_size, sign_size=struct.unpack("<2I",b[8:16])
bad=bytearray(b)
bad[16+body_size+sign_size//2]^=1
(d/"wrong-key.shpak").write_bytes(bad)
payload_offset=16+body_size+sign_size
data_offset,=struct.unpack_from("<Q",b,payload_offset+24)
b[payload_offset+data_offset+7]^=1
(d/"tampered.shpak").write_bytes(b)
pack=(d/"outside.pck").read_bytes()
body=json.dumps(dict(schema=1,content_api="shanghai-v92",region="devtest",revision=3,
                     tiles=["0_0"],bytes=len(pack),sha256=hashlib.sha256(pack).hexdigest())).encode()
sig=subprocess.check_output(["openssl","dgst","-sha256","-sign",str(d/"test-key.pem")],input=body)
(d/"foreign.shpak").write_bytes(struct.pack("<8s2I",b"SHRGN001",len(body),len(sig))+body+sig+pack)
PY
"$root/tools/godot.sh" --headless --script res://tests/offline_regions.gd -- check "$work"
