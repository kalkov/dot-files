#!/usr/bin/env bash
set -eu

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if ! command -v codex >/dev/null; then
    echo "Install the Codex CLI before applying its status line." >&2
    exit 1
fi

python3 - "$repo_dir/full/.codex/statusline.json" <<'PY'
import json
from pathlib import Path
import subprocess
import sys

fields = json.loads(Path(sys.argv[1]).read_text())
with subprocess.Popen(
    ["codex", "app-server", "--listen", "stdio://"],
    stdin=subprocess.PIPE,
    stdout=subprocess.PIPE,
    text=True,
    cwd="/",
) as server:
    def send(message):
        server.stdin.write(json.dumps(message) + "\n")
        server.stdin.flush()

    def reply(request_id):
        for line in server.stdout:
            response = json.loads(line)
            if response.get("id") != request_id:
                continue
            if "error" in response:
                sys.exit(response["error"]["message"])
            return response["result"]
        sys.exit("Codex closed the connection before replying.")

    try:
        send({
            "id": 1,
            "method": "initialize",
            "params": {"clientInfo": {"name": "dot-files", "version": "1"}},
        })
        reply(1)
        send({"method": "initialized"})
        send({
            "id": 2,
            "method": "config/value/write",
            "params": {
                "keyPath": "tui.status_line",
                "value": fields,
                "mergeStrategy": "replace",
            },
        })
        result = reply(2)
        print(f"Installed Codex status line in {result['filePath']}")
        if result.get("overriddenMetadata"):
            print(result["overriddenMetadata"]["message"], file=sys.stderr)
    finally:
        server.stdin.close()
PY
