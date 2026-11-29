#!/usr/bin/env python3
"""Independently verify V7 files and match them against actual engine bindings."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import struct
from io import BytesIO

from asset_catalog import ROOT
from prepare_textures import validate_jpg

def exr_size(raw):
    stream=BytesIO(raw)
    if stream.read(4)!=b"\x76\x2f\x31\x01":
        raise ValueError("Not OpenEXR")
    stream.read(4)
    def token():
        data=bytearray()
        while True:
            value=stream.read(1)
            if not value:
                raise ValueError("Truncated EXR header")
            if value==b"\0":
                return bytes(data)
            data.extend(value)
    while name:=token():
        attribute=token()
        length,=struct.unpack("<I",stream.read(4))
        payload=stream.read(length)
        if name==b"dataWindow" and attribute==b"box2i":
            x0,y0,x1,y1=struct.unpack("<4i",payload)
            return [x1-x0+1,y1-y0+1]
    raise ValueError("EXR lacks data window")

def main():
    args=argparse.ArgumentParser()
    args.add_argument("--bindings",type=Path)
    options=args.parse_args()
    bindings=set()
    if options.bindings:
        with options.bindings.open() as stream:
            bindings={r["texture"] for r in csv.DictReader(stream)}
    source=json.loads((ROOT/"docs/v7-asset-downloads.json").read_text())
    for record in source:
        if record["status"]!="verified_download":
            print("FAIL",record["asset_id"],record.get("reason"))
            continue
        matched=[]
        for entry in record["files"]:
            path=ROOT/entry["path"]
            raw=path.read_bytes()
            assert hashlib.sha256(raw).hexdigest()==entry["sha256"],path
            if path.suffix==".jpg":
                validate_jpg(raw,1024)
            elif path.suffix==".exr":
                assert exr_size(raw)==entry["resolution"],path
            else:
                assert struct.unpack("<4sII",raw[:12])==(b"glTF",2,len(raw)),path
            matched.append(f'res://{entry["path"]}' in bindings)
        print("PASS",record["asset_id"],"verified files",len(matched),"runtime texture bindings",sum(matched))

if __name__=="__main__":
    main()
