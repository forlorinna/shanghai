#!/usr/bin/env python3
"""Validate the self-contained ARM64 Android export with Google's tools."""
import hashlib
import io
import json
import os
import re
import struct
import subprocess
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
apk = Path(sys.argv[1]) if len(sys.argv) > 1 else root / 'builds/hyperos4/android/Shanghai-Skyline-V9.2.3-ARM64.apk'
sdk = Path(os.environ.get('ANDROID_SDK_ROOT', root / 'tools/android-sdk'))
tools = Path(os.environ.get('ANDROID_BUILD_TOOLS', sdk / 'build-tools/36.0.0'))

def query(tool, *args):
    return subprocess.check_output([str(tools / tool), *args], text=True)

signing = query('apksigner', 'verify', '--verbose', '--print-certs', str(apk))
assert 'APK Signature Scheme v2): true' in signing
assert 'APK Signature Scheme v3): true' in signing
certificate = (root / 'docs/android-release-certificate.sha256').read_text().strip()
assert f'certificate SHA-256 digest: {certificate}' in signing, 'V0.1 release certificate mismatch'
badging = query('aapt', 'dump', 'badging', str(apk))
preset = (root / 'export_presets.cfg').read_text()
code = re.search(r'^version/code=(\d+)$', preset, re.M).group(1)
version = re.search(r'^version/name="([^"]+)"$', preset, re.M).group(1)
compat = "--compat" in sys.argv[2:]
preview = "--preview" in sys.argv[2:]
preserve_v7_policy = "--preserve-v7-policy" in sys.argv[2:]
if compat:
    from repack_android_compat import CODE, VERSION

    code, version = (code if preview else str(CODE)), VERSION
    legacy = query('apksigner', 'verify', '--min-sdk-version', '23', '--max-sdk-version', '23',
                   '--verbose', str(apk))
    assert "Verified using v1 scheme (JAR signing): true" in legacy
    expected_location = "auto" if preserve_v7_policy else "internalOnly"
    assert f"install-location:'{expected_location}'" in badging
assert f"name='com.shanghai.openworld' versionCode='{code}' versionName='{version}'" in badging
assert "application-label:'魔都天际线'" in badging
assert "targetSdkVersion:'36'" in badging and "sdkVersion:'24'" in badging
assert "native-code: 'arm64-v8a'" in badging
permissions = re.findall(r"uses-permission(?:-sdk-23)?: name='([^']+)'", badging)
assert permissions == ['android.permission.VIBRATE'], permissions
manifest = query('aapt', 'dump', 'xmltree', str(apk), 'AndroidManifest.xml')
aapt2_badging = subprocess.run([str(tools/'aapt2'), 'dump', 'badging', str(apk)],
                              check=True, text=True, capture_output=True)
unexpected = [line for line in aapt2_badging.stderr.splitlines()
              if '--integrated' in sys.argv[2:] or 'mipmap/themed_icon' not in line]
assert not unexpected, unexpected
query('aapt2', 'dump', 'xmltree', str(apk), '--file', 'AndroidManifest.xml')
query('zipalign', '-c', '-P', '16', '-v', '4', str(apk))
assert re.search(r'screenOrientation.*=\(type 0x10\)(?:0x6|0xb)\b', manifest)
with ZipFile(apk) as pack:
    assert pack.testzip() is None
    names = set(pack.namelist())
    assert len(names) == len(pack.infolist()), "Duplicate ZIP entries"
    assert all(name.isascii() for name in names), "Non-ASCII ZIP entry path"
    assert not any(name.startswith("assets/ASSET_MANIFEST.") and name.endswith(".translation") for name in names)
    assert all(".." not in Path(p).parts and not p.startswith("/") for p in names)
    for required in ['AndroidManifest.xml', 'resources.arsc', 'classes.dex', 'assets/project.binary',
                     'assets/maps/city.json', 'assets/maps/transport_v9.json', 'assets/assets/landmarks/models/lujiazui_skywalk.json', 'assets/assets.sparsepck',
                     'assets/maps/chunks/skyline.scn', 'assets/assets/licenses/V07-ASSET-MANIFEST.txt', 'assets/assets/licenses/V04-ASSET-CREDITS.txt']:
        assert required in names, required
    chunks = [name for name in names if name.startswith('assets/maps/chunks/') and name.endswith('.scn')]
    assert len(chunks) == (142 if preview else 141), len(chunks)
    reality = json.loads(pack.read("assets/maps/reality/index.json"))
    assert len(reality["buildings"]) >= 12
    if "--integrated" in sys.argv[2:]:
        assert 'res/mipmap-anydpi-v26/themed_icon.xml' in names
        assert {"178410323", "178410325"} <= reality["buildings"].keys()
        assert any("/systems/offline_regions." in name for name in names)
        assert "assets/assets/licenses/offline-region-public-key.pem.txt" in names
        for model in ("asia_bund1", "shanghai_club_bund2"):
            for lod in ("near", "far"):
                assert any(f"/{model}_{lod}.glb-" in name and name.endswith(".scn") for name in names), (model, lod)
    if preview:
        if int(code) >= 24:
            identity = json.loads(pack.read("assets/assets/build_identity.json"))
            assert identity["build_code"] == int(code)
            assert identity["version_name"] == version
            assert re.fullmatch("[0-9a-f]{40}", identity["commit"])
            for resource, digest in identity["map_sha256"].items():
                assert hashlib.sha256(pack.read("assets/" + resource)).hexdigest() == digest
            manifest_path = "assets/ASSET_MANIFEST.csv"
            assert hashlib.sha256(pack.read(manifest_path)).hexdigest() == identity["asset_manifest_sha256"]
            assert "assets/maps/yanan_public_routes.json" in names
            assert "assets/systems/build_diagnostics.gdc" in names
            for lod in ("near", "far"):
                assert any(f"/tiantong_exit3_{lod}.glb-" in name and name.endswith(".scn") for name in names), lod
        transport = json.loads(pack.read("assets/maps/transport_v9.json"))
        assert transport["stations"]["tiantong"]["exit"]["ref"] == "3"
        assert transport["stations"]["pudong14"]["exit"]["ref"] == "2"
        models = ["ioniq5_v10", "ioniq5_v10_traffic", "swfc_mid"]
        if int(code) >= 22:
            models += [
                "model3_v10_near", "model3_v10_traffic",
                "rrs_l494_v10_near", "rrs_l494_v10_traffic",
                "huangpu_memorial_near", "huangpu_memorial_far",
                "pudong14_exit2_near", "pudong14_exit2_far", "shanghai_mid",
            ]
            for script in ("assets/landmarks/waibaidu_road", "systems/huangpu_memorial",
                           "assets/vehicles/rrs_l494_vehicle"):
                assert any(name.startswith(f"assets/{script}.") for name in names), script
        for model in models:
            assert any(f"/{model}.glb-" in name and name.endswith(".scn") for name in names), model
    for tile in reality["tiles"] + ["skyline"]:
        assert f"assets/maps/reality/{tile}.scn" in names, tile
    for model in ("waibaidu_v9_near", "waibaidu_v9_far", "aurora_near", "palace_near", "news17_near", "bank24_near", "citigroup_near", "taiping_near", "bank23_near", "bund18_near", "jinmao_near", "shanghai_near", "swfc_near", "bund_bench", "peace_near", "ifc_north_near", "ifc_south_near", "ifc_mall_near", "super_brand_mall_near", "reality_tree", "reality_tree_far"):
        assert any(f"/{model}.glb-" in name and name.endswith(".scn") for name in names), model
    assert any(name.endswith(".etc2.ctex") and "concrete_pavers_albedo" in name for name in names)
    assert any(name.endswith(".etc2.ctex") and "snow_albedo" in name for name in names)
    assert any(name.endswith(".etc2.ctex") and "bund_setts_albedo" in name for name in names)
    assert any(name.endswith(".etc2.ctex") and "bund_granite_albedo" in name for name in names)
    assert any(name.endswith(".etc2.ctex") and "coursed_stone_albedo" in name for name in names)
    assert any(name.endswith(".etc2.ctex") and "v7_granite_news_albedo" in name for name in names)
    assert any("/day.exr-" in name and name.endswith(".ctex") for name in names)
    assert any("v7_bridge_steel_albedo" in name and name.endswith(".ctex") for name in names)
    assert any("/systems/metro." in name for name in names)
    if int(code) >= 19:
        expected_metro = json.loads((root/'assets/models/metro/geometry.json').read_text())
        for model in expected_metro:
            assert any(f"/{model}.glb-" in name and name.endswith(".scn") for name in names), model
        for station in ("lujiazui", "nanjing", "pudong", "pudong14", "yuyuan", "tiantong"):
            for lang in ("zh", "en"):
                sample = f"/{station}_{lang}.ogg-"
                assert any(sample in name and name.endswith(".oggvorbisstr") for name in names), sample
    assert any("/systems/environment_controls." in name for name in names)
    assert any(name.endswith('.etc2.ctex') and 'asphalt_02_diff_1k' in name for name in names)
    assert any('granite_albedo.jpg' in n and n.endswith('.etc2.ctex') for n in names)
    assert any('/systems/flight.' in n for n in names)
    for model in ['air_duct', 'sedan_near', 'suv_near', 'm4_near', 'city_bus_near', 'city_bus_traffic',
                  'lujiazui_protagonist', 'lujiazui_skywalk']:
        assert any(f'/{model}.glb-' in name and name.endswith('.scn') for name in names), model
    assert not any(name.endswith(('.p12','.jks','.keystore','/password')) for name in names)
    assert re.search(r'org\.godotengine\.rendering\.method[^\n]*\n\s+A: android:value[^=]*="mobile"', manifest)
    for feature in ("android.hardware.vulkan.level", "android.hardware.vulkan.version"):
        if compat and not preserve_v7_policy:
            assert feature not in manifest
        else:
            assert f"uses-feature-not-required: name='{feature}'" in badging
    assert re.search(r"extractNativeLibs.*=\(type 0x12\)0xffffffff", manifest)
    native = sorted(name for name in names if name.startswith('lib/') and name.endswith('.so'))
    assert native and all(lib.startswith('lib/arm64-v8a/') for lib in native)
    for lib in native:
        entry = pack.getinfo(lib)
        assert entry.compress_type == ZIP_DEFLATED, lib
        data = io.BytesIO(pack.read(lib))
        header = data.read(64)
        assert header[:6] == b'\x7fELF\x02\x01'
        assert struct.unpack_from('<H', header, 18)[0] == 183
        program_headers_at = struct.unpack_from('<Q', header, 32)[0]
        entry_size, entry_count = struct.unpack_from('<HH', header, 54)
        loads = []
        for i in range(entry_count):
            data.seek(program_headers_at + i * entry_size)
            segment = data.read(entry_size)
            if struct.unpack_from('<I', segment)[0] == 1:
                loads.append(struct.unpack_from('<Q', segment, 48)[0])
        assert loads and all(align >= 16384 for align in loads), (lib, loads)
        print(f'PASS {lib}: ARM64, V7-style compressed and extractable, 16 KiB ELF segments')
with apk.open('rb') as stream:
    digest = hashlib.file_digest(stream, 'sha256').hexdigest()
print(f'PASS original release signature, Android 16 target, landscape, permission allowlist, renderer routes, ETC2 texture and {len(chunks)} city scenes')
print(f'SHA256 {digest}')
