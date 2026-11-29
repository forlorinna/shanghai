"""Validate image payloads and pack the official glTF download into a Godot-ready GLB."""
from io import BytesIO
import json
import struct
from pathlib import PurePosixPath

from PIL import Image

def validate_jpg(content, resolution):
    if not content.startswith(b"\xff\xd8\xff"):
        raise ValueError("Expected a JPEG payload")
    with Image.open(BytesIO(content)) as image:
        dimensions = image.size
        image.load()
    if max(dimensions) != resolution:
        raise ValueError(f"Expected {resolution} pixels, found {dimensions}")
    return dimensions

def _aligned(raw, pad=b"\0"):
    return raw + pad * (-len(raw) % 4)

def package_gltf(manifest, fetch):
    scene = json.loads(fetch(manifest))
    include = manifest["include"]
    if len(scene["buffers"]) != 1:
        raise ValueError("Exporter expects one source buffer")
    def dependency(uri):
        path = PurePosixPath(uri)
        if path.is_absolute() or ".." in path.parts or uri not in include:
            raise ValueError(f"Invalid dependency URI {uri!r}")
        return fetch(include[uri])
    data = _aligned(dependency(scene["buffers"][0].pop("uri")))
    for image in scene["images"]:
        raw = dependency(image.pop("uri"))
        with Image.open(BytesIO(raw)) as decoded:
            if decoded.format not in ("PNG","JPEG"):
                raise ValueError("Unsupported model dependency image")
            image["mimeType"] = "image/png" if decoded.format=="PNG" else "image/jpeg"
            decoded.load()
        image["bufferView"] = len(scene["bufferViews"])
        scene["bufferViews"].append({"buffer":0,"byteOffset":len(data),"byteLength":len(raw)})
        data += _aligned(raw)
    scene["buffers"][0]["byteLength"] = len(data)
    head = _aligned(json.dumps(scene,separators=(",",":")).encode(),b" ")
    chunks = struct.pack("<I4s",len(head),b"JSON")+head+struct.pack("<I4s",len(data),b"BIN\0")+data
    return struct.pack("<4sII",b"glTF",2,len(chunks)+12)+chunks

if __name__ == "__main__":
    import argparse
    from pathlib import Path
    parser = argparse.ArgumentParser()
    parser.add_argument("texture", type=Path)
    parser.add_argument("resolution", type=int)
    args = parser.parse_args()
    print(validate_jpg(args.texture.read_bytes(), args.resolution))
