#!/usr/bin/env python3
"""Sign a bounded, namespaced regional Godot PCK with the release key."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
from tempfile import TemporaryDirectory

MAX_PACK = 1024**3
ALLOWED_EXTENSIONS = {".scn", ".res", ".ctex", ".mesh", ".jpg", ".png", ".webp", ".remap"}

def check_pack(path, region, tiles):
    ending = path.stat().st_size
    if not 100 <= ending <= MAX_PACK:
        raise ValueError("Region PCK must be between 100 bytes and 1 GiB")
    paths = set()
    with path.open("rb") as stream:
        magic, version, major, minor, _, flags, base, directory = struct.unpack("<4s5I2Q", stream.read(40))
        if (magic != b"GDPC" or version not in (3,4) or major != 4 or minor > 7
                or flags & ~2 or not 40 <= directory <= ending-4 or not 40 <= base < ending):
            raise ValueError("Expected a complete, unencrypted Godot 4.7 region PCK")
        stream.seek(directory)
        count, = struct.unpack("<I",stream.read(4))
        if not len(tiles) <= count <= 65536:
            raise ValueError("Invalid PCK directory size")
        for _ in range(count):
            length, = struct.unpack("<I",stream.read(4))
            if not 4 <= length <= 512:
                raise ValueError("Invalid PCK path size")
            name = stream.read(length).rstrip(b"\0").decode("ascii").removeprefix("res://")
            offset, size, _, flags = struct.unpack("<2Q16sI",stream.read(36))
            if (not name.startswith(f"hd_regions/{region}/") or ".." in name or "//" in name
                    or not re.fullmatch(r"[a-zA-Z0-9_./-]+",name) or name in paths
                    or Path(name).suffix not in ALLOWED_EXTENSIONS or flags or size + offset > ending-base):
                raise ValueError(f"Resource is outside the permitted region: {name!r}")
            paths.add(name)
    for tile in tiles:
        if f"hd_regions/{region}/tiles/{tile}.scn" not in paths:
            raise ValueError(f"Region does not contain a scene for {tile}")

def sign(args):
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,39}", args.region):
        raise ValueError("Invalid region name")
    if not 1 <= args.revision <= 2147483647 or not 1 <= len(args.tiles) <= 64 or len(set(args.tiles))!=len(args.tiles):
        raise ValueError("Invalid revision or tile count")
    if any(not re.fullmatch(r"-?[0-9]{1,3}_-?[0-9]{1,3}",tile) for tile in args.tiles):
        raise ValueError("Invalid tile coordinate")
    check_pack(args.pck,args.region,args.tiles)
    with args.pck.open("rb") as stream:
        sha=hashlib.file_digest(stream,"sha256").hexdigest()
    identity={"schema":1,"content_api":"shanghai-v92","region":args.region,
              "revision":args.revision,"tiles":args.tiles,"bytes":args.pck.stat().st_size,
              "sha256":sha}
    if args.base_build is not None:
        if not 24 <= args.base_build <= 2147483647:
            raise ValueError("Invalid target build")
        identity["base_build"]=args.base_build
    body=json.dumps(identity,separators=(",",":"),sort_keys=True).encode()
    command=["openssl","dgst","-sha256","-sign",str(args.key)]
    if args.password_file:
        command += ["-passin","file:"+str(args.password_file)]
    signature=subprocess.check_output(command,input=body)
    with TemporaryDirectory() as scratch:
        sig=Path(scratch)/"signature.bin"
        sig.write_bytes(signature)
        subprocess.run(["openssl","dgst","-sha256","-verify",str(args.public_key),
                        "-signature",str(sig)],input=body,check=True)
    temporary=args.output.with_suffix(".shpak.partial")
    with temporary.open("wb") as out, args.pck.open("rb") as payload:
        out.write(struct.pack("<8s2I",b"SHRGN001",len(body),len(signature)))
        out.write(body)
        out.write(signature)
        shutil.copyfileobj(payload,out,1024**2)
    temporary.replace(args.output)

if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pck",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--region",required=True)
    parser.add_argument("--base-build", type=int)
    parser.add_argument("--revision",required=True,type=int)
    parser.add_argument("--key",required=True,type=Path)
    parser.add_argument("--password-file",type=Path)
    parser.add_argument("--public-key",type=Path,default=Path("assets/licenses/offline-region-public-key.pem.txt"))
    parser.add_argument("--tiles",nargs="+",default=[])
    parser.add_argument("--tile",action="append",default=[],help="Repeat --tile=ID for negative coordinates")
    args = parser.parse_args()
    args.tiles.extend(args.tile)
    sign(args)
