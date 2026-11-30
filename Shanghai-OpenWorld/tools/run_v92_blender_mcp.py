#!/usr/bin/env python3
"""Run trusted project modeling through the pinned Blender MCP stdio API."""
import argparse
import asyncio
from datetime import timedelta
import hashlib
import json
from pathlib import Path

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

ROOT = Path(__file__).resolve().parents[1]


async def run(server, home, port, destination, asset):
    transport = StdioServerParameters(
        command=str(server), env={"HOME":str(home), "BLENDER_HOST":"127.0.0.1", "BLENDER_PORT":str(port)})
    async with stdio_client(transport) as streams:
        async with ClientSession(*streams, read_timeout_seconds=timedelta(seconds=120)) as session:
            greeting = await session.initialize()
            available = {tool.name for tool in (await session.list_tools()).tools}
            print("MCP initialize", greeting.serverInfo.name, greeting.serverInfo.version, flush=True)
            for required in ("get_scene_info", "execute_blender_code"):
                assert required in available, required
            original = await session.call_tool("get_scene_info", {})
            assert not original.isError, original
            print("MCP get_scene_info", str(original.content)[:420], flush=True)
            if asset == "metro":
                worker = f"from build_metro_hard_reset import build\nbuild(Path({str(destination)!r}))"
                files = (destination/"lujiazui2.glb", destination/"car2.glb",
                         destination/"metro_public_spaces.blend")
            elif asset == "bund":
                worker = f"from build_v92_bund_pair import build\nbuild(Path({str(destination)!r}))"
                files = tuple(destination / folder / f"{name}{suffix}"
                              for name in ("asia_bund1","shanghai_club_bund2")
                              for folder, suffix in (("reality","_near.glb"),("reality","_far.glb"),
                                                     ("source_blend",".blend")))
            elif asset == "v10-huangpu-memorial":
                worker = f"from build_v10_huangpu_memorial import build\nbuild(Path({str(destination)!r}), reset_scene=False)"
                files = (destination/"landmarks/huangpu_memorial_near.glb",
                         destination/"landmarks/huangpu_memorial_far.glb",
                         destination/"source_blend/huangpu_memorial.blend")
            elif asset == "v10-bund18":
                worker = f"from build_v10_bund18 import build\nbuild(Path({str(destination)!r}), reset_scene=False)"
                files = (destination/"reality/bund18_near.glb", destination/"reality/bund18_far.glb",
                         destination/"source_blend/bund18.blend")
            elif asset == "v10-jinmao":
                worker = f"from build_v10_jinmao import build\nbuild(Path({str(destination)!r}), reset_scene=False)"
                files = (destination/"landmarks/jinmao_near.glb", destination/"landmarks/jinmao_far.glb",
                         destination/"source_blend/jinmao.blend")
            elif asset == "v10-swfc":
                worker = f"from build_v10_swfc import build\nbuild(Path({str(destination)!r}), reset_scene=False)"
                files = tuple(destination/"landmarks"/f"swfc_{lod}.glb" for lod in ("near","mid","far"))
                files += (destination/"source_blend/swfc.blend",)
            elif asset == "v10-shanghai":
                worker = f"from build_v10_shanghai_tower import build\nbuild(Path({str(destination)!r}), reset_scene=False)"
                files = tuple(destination/"landmarks"/f"shanghai_{lod}.glb" for lod in ("near","mid","far"))
                files += (destination/"source_blend/shanghai.blend",)
            elif asset.startswith("trinity"):
                names = ("jinmao","shanghai","swfc") if asset == "trinity" else (asset.split("-",1)[1],)
                worker = f"from build_v92_trinity import build\nbuild(Path({str(destination)!r}), {names!r}, reset_scene=False)"
                files = tuple(destination / folder / f"{name}{suffix}" for name in names
                              for folder, suffix in (("landmarks","_near.glb"),("landmarks","_far.glb"),
                                                     ("source_blend",".blend")))
            else:
                worker = f"from build_v92_swfc import build\nbuild(Path({str(destination)!r}), reset_scene=False)"
                files = (destination/"landmarks/swfc_near.glb", destination/"landmarks/swfc_far.glb",
                         destination/"source_blend/swfc.blend")
            code = f"""from pathlib import Path
import sys
sys.path.insert(0, {str(ROOT / "tools")!r})
{worker}
print('ASSET_MODEL_WRITTEN')"""
            answer = await session.call_tool("execute_blender_code", {"code":code})
            assert not answer.isError and "ASSET_MODEL_WRITTEN" in str(answer.content), answer
            print("MCP execute_blender_code", str(answer.content)[-1200:])
            print(json.dumps([{"file":str(file), "bytes":file.stat().st_size,
                               "sha256":hashlib.sha256(file.read_bytes()).hexdigest()} for file in files]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("server",type=Path)
    parser.add_argument("home",type=Path)
    parser.add_argument("destination",type=Path)
    parser.add_argument("--port",type=int,default=19876)
    parser.add_argument("--asset", choices=("swfc","metro","bund","trinity","trinity-jinmao","trinity-shanghai","trinity-swfc","v10-huangpu-memorial","v10-bund18","v10-jinmao","v10-swfc","v10-shanghai"), default="swfc")
    args = parser.parse_args()
    asyncio.run(run(args.server,args.home,args.port,args.destination,args.asset))
