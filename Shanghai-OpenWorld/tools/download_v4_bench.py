#!/usr/bin/env python3
"""Pack the official Poly Haven bench into a self-contained GLB."""
import hashlib
import json
from pathlib import Path
import struct

from download_v4_surfaces import download

ROOT = Path(__file__).resolve().parents[1]
ASSET = "painted_wooden_bench"
API = f"https://api.polyhaven.com/files/{ASSET}"
OUT = ROOT / "assets/scenery/lujiazui/bund_bench.glb"

def verified(spec):
    data = download(spec["url"])
    assert len(data) == spec["size"] and hashlib.md5(data).hexdigest() == spec["md5"], spec["url"]
    return data

def align(data, byte=b"\x00"):
    return data + byte * (-len(data) % 4)

def main():
    spec = json.loads(download(API))["gltf"]["1k"]["gltf"]
    model = json.loads(verified(spec))
    members = spec["include"]
    assert len(model["buffers"]) == 1
    source_buffer = model["buffers"][0].pop("uri")
    bin_data = align(verified(members[source_buffer]))
    for image in model["images"]:
        source_image = image.pop("uri")
        data = verified(members[source_image])
        assert data.startswith(b"\xff\xd8\xff"), source_image
        image["mimeType"] = "image/jpeg"
        image["bufferView"] = len(model["bufferViews"])
        model["bufferViews"].append({"buffer": 0, "byteOffset": len(bin_data), "byteLength": len(data)})
        bin_data += align(data)
    model["buffers"][0]["byteLength"] = len(bin_data)
    metadata = align(json.dumps(model,separators=(",",":")).encode(),b" ")
    content = struct.pack("<I4s",len(metadata),b"JSON") + metadata
    content += struct.pack("<I4s",len(bin_data),b"BIN\x00") + bin_data
    OUT.write_bytes(struct.pack("<4sII",b"glTF",2,len(content)+12)+content)
    result = dict(asset_id=ASSET, license="CC0-1.0", author="Kirill Sannikov",
                  source=f"https://polyhaven.com/a/{ASSET}", api=API, original=spec,
                  path=str(OUT.relative_to(ROOT)), bytes=OUT.stat().st_size,
                  sha256=hashlib.sha256(OUT.read_bytes()).hexdigest())
    (ROOT/"docs/v4-bench-download.json").write_text(json.dumps(result,indent=2)+"\n")
    print(OUT.relative_to(ROOT),OUT.stat().st_size,result["sha256"])

if __name__ == "__main__":
    main()
