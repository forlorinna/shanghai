#!/usr/bin/env python3
"""Rewrap the integrated content using the Android shell from the tested V7 APK."""
import argparse
import shutil
import struct
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile, ZipInfo

from fix_android_manifest import ANDROID_NS, strings, u16, u32


THEMED_ICON = "res/mipmap-anydpi-v26/themed_icon.xml"
OLD_VERSION = "7.0.0"
VERSION = "9.2.4"
CODE = 20
VULKAN_FEATURES = {"android.hardware.vulkan.level", "android.hardware.vulkan.version"}


def compatibility_manifest(xml, code, preserve_v7_policy=False):
    assert u16(xml, 0) == 3 and u32(xml, 4) == len(xml)
    start = u16(xml, 2)
    chunks = []
    pos = start
    while pos < len(xml):
        size = u32(xml, pos + 4)
        assert 8 <= size <= len(xml) - pos
        chunks.append(bytearray(xml[pos:pos + size]))
        pos += size
    pool = next(chunk for chunk in chunks if u16(chunk, 0) == 1)
    names = strings(pool)
    encoding = "utf-8" if u32(pool, 16) & 0x100 else "utf-16-le"
    old = OLD_VERSION.encode(encoding)
    assert names.count(OLD_VERSION) == 1 and pool.count(old) == 1
    pool[:] = pool.replace(old, VERSION.encode(encoding))
    output = []
    dropped = set()
    skip_end = False
    for chunk in chunks:
        kind = u16(chunk, 0)
        if skip_end:
            assert kind == 0x103 and names[u32(chunk, 20)] == "uses-feature"
            skip_end = False
            continue
        if kind == 0x102:
            tag = names[u32(chunk, 20)]
            first, stride, count = struct.unpack_from("<3H", chunk, 24)
            attrs = {names[u32(chunk, at + 4)]: at
                     for at in range(16 + first, 16 + first + stride * count, stride)}
            if tag == "manifest":
                code_at = attrs["versionCode"]
                location_at = attrs["installLocation"]
                assert u32(chunk, code_at) == names.index(ANDROID_NS)
                assert chunk[code_at + 15] == chunk[location_at + 15] == 0x10
                assert u32(chunk, code_at + 16) == 14
                assert names[u32(chunk, attrs["versionName"] + 16)] == OLD_VERSION
                struct.pack_into("<I", chunk, code_at + 16, code)
                if not preserve_v7_policy:
                    struct.pack_into("<I", chunk, location_at + 16, 1)
            elif not preserve_v7_policy and tag == "uses-feature" and "name" in attrs:
                feature = names[u32(chunk, attrs["name"] + 16)]
                if feature in VULKAN_FEATURES:
                    dropped.add(feature)
                    skip_end = True
                    continue
        output.append(chunk)
    assert not skip_end and dropped == (set() if preserve_v7_policy else VULKAN_FEATURES)
    payload = bytearray(xml[:start]) + b"".join(output)
    struct.pack_into("<I", payload, 4, len(payload))
    return payload


def signature_entry(name):
    if not name.startswith("META-INF/"):
        return False
    return name.upper() == "META-INF/MANIFEST.MF" or name.upper().endswith((".SF", ".RSA", ".DSA", ".EC"))


def copy_entry(source, item, target):
    clean = ZipInfo(item.filename, item.date_time)
    clean.compress_type = ZIP_STORED if item.filename == "resources.arsc" else item.compress_type
    clean.file_size = item.file_size
    with source.open(item) as incoming, target.open(clean, "w") as outgoing:
        shutil.copyfileobj(incoming, outgoing, 1024 * 1024)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tested_v7", type=Path)
    parser.add_argument("integrated", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--version-code", default=CODE, type=int)
    parser.add_argument("--template", type=Path, help="Official Godot Android template for the themed icon")
    parser.add_argument("--preserve-v7-policy", action="store_true",
                        help="Keep the tested shell manifest apart from versionCode/versionName.")
    args = parser.parse_args()
    if not 14 < args.version_code < 2**31:
        parser.error("the build code must exceed the V7 shell code")
    with (ZipFile(args.tested_v7) as v7, ZipFile(args.integrated) as integrated,
          ZipFile(args.output, "x", allowZip64=False) as target):
        for critical in ("resources.arsc", "classes.dex", "lib/arm64-v8a/libgodot_android.so",
                         "lib/arm64-v8a/libc++_shared.so"):
            assert v7.getinfo(critical).CRC == integrated.getinfo(critical).CRC, critical
        for item in v7.infolist():
            name = item.filename
            if name.startswith("assets/") or signature_entry(name):
                continue
            if name == "AndroidManifest.xml":
                target.writestr(name, compatibility_manifest(v7.read(item), args.version_code, args.preserve_v7_policy), compress_type=item.compress_type)
            else:
                copy_entry(v7, item, target)
        if THEMED_ICON not in v7.namelist():
            if THEMED_ICON in integrated.namelist():
                copy_entry(integrated, integrated.getinfo(THEMED_ICON), target)
            elif args.template:
                with ZipFile(args.template) as template:
                    copy_entry(template, template.getinfo(THEMED_ICON), target)
            else:
                raise ValueError("The export omitted the themed icon; pass the matching Godot template")
        for item in integrated.infolist():
            if item.filename.startswith("assets/"):
                assert item.filename.isascii()
                copy_entry(integrated, item, target)


if __name__ == "__main__":
    main()
