"""Invoke the L494 scene through the existing pinned, local Blender MCP server."""
import argparse
import asyncio
from datetime import timedelta
from pathlib import Path

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

ROOT = Path(__file__).resolve().parents[1]


async def run(server, port, output):
    parameters = StdioServerParameters(command=str(server), env={
        "BLENDER_HOST": "127.0.0.1", "BLENDER_PORT": str(port)
    })
    async with stdio_client(parameters) as streams:
        async with ClientSession(*streams, read_timeout_seconds=timedelta(seconds=90)) as client:
            await client.initialize()
            original = await client.call_tool("get_scene_info", {})
            if original.isError:
                raise RuntimeError(original)
            print("L494_MCP_SCENE_BEFORE", str(original.content)[:240])
            program = f"""
from pathlib import Path
import sys
sys.path.insert(0, {str(ROOT / 'tools')!r})
from build_l494_photo_registered import export
export(Path({str(output.resolve())!r}))
"""
            built = await client.call_tool("execute_blender_code", {"code": program})
            if built.isError or "PHOTO_REGISTERED_WRITTEN traffic" not in str(built.content):
                raise RuntimeError(str(built.content)[-2400:])
            print("L494_MCP_EXPORT", str(built.content)[-370:])


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("pinned_server", type=Path)
    args.add_argument("output", type=Path)
    args.add_argument("--port", type=int, default=19954)
    config = args.parse_args()
    asyncio.run(run(config.pinned_server, config.port, config.output))
