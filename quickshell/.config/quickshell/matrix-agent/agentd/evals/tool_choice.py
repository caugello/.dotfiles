#!/usr/bin/env python3
"""Tool-choice eval (docs/agent/adr.md, ADR-9): does the model pick the right
first tool among all of matrix-mcp's tools? Nothing is executed: each case is
one model call with the real tool definitions and agentd's instructions, and
only the model's first tool call (or none) is checked.

Run after any change to the model, the instructions or the tools:
  ~/.local/share/agent/venv/bin/python evals/tool_choice.py [model ...]
"""
import asyncio
import json
import os
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
os.environ.setdefault("PYDANTIC_AI_NO_BANNER", "1")

from fastmcp import Client                                   # noqa: E402
from fastmcp.client.transports import StdioTransport          # noqa: E402
from openai import AsyncOpenAI                                # noqa: E402

import agentd                                                 # noqa: E402  (instructions, model, proxy)

# (request, acceptable first tools; empty = no tool should be called)
CASES = [
    ("is my headset connected?", {"connectivity"}),
    ("am I online right now?", {"connectivity"}),
    ("where's my hyprland config file?", {"find_files"}),
    ("find my resume pdf", {"find_files"}),
    ("how much disk space do I have left?", {"disk_usage"}),
    ("what's eating space in my home folder?", {"disk_usage"}),
    ("did anything crash in the last hour?", {"recent_errors"}),
    ("are there errors in the system log?", {"recent_errors"}),
    ("what's the weather like?", {"clock"}),
    ("will it rain tomorrow?", {"clock"}),
    ("which week number are we in?", {"clock"}),
    ("open spotify", {"open_app"}),
    ("launch the file manager", {"open_app"}),
    ("dim the laptop screen to 30%", {"set_brightness"}),
    ("I'm on battery, make it run cooler and quieter", {"set_power_profile"}),
    ("turn on do not disturb", {"set_modes"}),
    ("keep the screen awake while I watch this", {"set_modes"}),
    ("is do not disturb on?", {"set_modes"}),
    ("turn the volume down to 20", {"set_volume"}),
    ("skip this song", {"media_control"}),
    ("what song is this?", {"now_playing"}),
    ("what windows do I have open?", {"list_windows"}),
    ("close the spotify window", {"list_windows", "close_window"}),
    ("why is my laptop so hot?", {"system_status"}),
    ("lock the screen", {"lock_screen"}),
    ("kill process 4199", {"kill_process"}),
    ("who are you?", set()),
]


async def tool_defs() -> list[dict]:
    transport = StdioTransport(command=sys.executable, args=[str(HERE.parent / "matrix_mcp.py")], env=agentd.tool_env())
    async with Client(transport) as c:
        return [{"type": "function", "function": {"name": t.name, "description": t.description or "",
                                                  "parameters": t.input_schema}} for t in await c.list_tools()]


async def run(model: str, tools: list[dict]):
    client = AsyncOpenAI(base_url=agentd.BASE, api_key=agentd.KEY)
    ok, times, fails = 0, [], []
    for text, expected in CASES:
        t0 = time.monotonic()
        r = await client.chat.completions.create(
            model=model, tools=tools, tool_choice="auto", max_tokens=600,
            messages=[{"role": "system", "content": agentd.INSTRUCTIONS}, {"role": "user", "content": text}])
        times.append(time.monotonic() - t0)
        calls = r.choices[0].message.tool_calls or []
        got = calls[0].function.name if calls else None
        good = (got in expected) if expected else got is None
        ok += good
        if not good:
            fails.append(f"    ✗ {text!r}: got {got}, want {sorted(expected) or 'no tool'}")
    print(f"{model}: {ok}/{len(CASES)} right first tool, median {sorted(times)[len(times) // 2]:.1f}s per call")
    print("\n".join(fails) or "    (no misses)")
    return ok


async def main():
    tools = await tool_defs()
    print(f"{len(tools)} tools")
    for model in sys.argv[1:] or [agentd.MODEL]:
        await run(model, tools)


if __name__ == "__main__":
    asyncio.run(main())
