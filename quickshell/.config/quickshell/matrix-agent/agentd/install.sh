#!/usr/bin/env bash
# Build agentd's private venv from the pinned lock (nothing system-wide).
#   ~/.local/share/agent/venv  ← requirements.lock (pydantic-ai-slim[openai,mcp] + fastmcp-slim[server])
# Re-run after editing the lock. Upgrade: uv pip install -U ... in the venv, test, then
#   uv pip freeze > requirements.lock
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
dest="$HOME/.local/share/agent"
command -v uv >/dev/null || { echo "agentd: needs uv (dnf install uv)" >&2; exit 1; }
mkdir -p "$dest"
[[ -x $dest/venv/bin/python ]] || uv venv -q --python 3.14 "$dest/venv"
VIRTUAL_ENV="$dest/venv" uv pip sync -q "$here/requirements.lock"
"$dest/venv/bin/python" -c "import pydantic_ai, fastmcp" && echo "agentd: venv ready ($dest/venv)"
