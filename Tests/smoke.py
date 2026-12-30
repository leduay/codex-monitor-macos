"""Exercise both command-line interfaces without reading session bodies."""
import json
import plistlib
import subprocess
from pathlib import Path

binary = Path("dist/Codex Monitor.app/Contents/MacOS/CodexMonitor").resolve()
report = json.loads(subprocess.check_output([binary, "--report"], timeout=60))
assert "totals" in report["sample"] and "files" in report
requests = [
    {"id": 1, "method": "initialize",
     "params": {"protocolVersion": "2025-06-18", "capabilities": {},
                "clientInfo": {"name": "smoke", "version": "1"}}},
    {"method": "notifications/initialized"},
    {"id": 2, "method": "tools/list"},
    {"id": 3, "method": "tools/call", "params": {"name": "codex_resource_summary", "arguments": {}}},
    {"id": 4, "method": "tools/call", "params": {"name": "open_session"}}
]
extra = ["analyze_memory", "get_recommendations", "simulate_optimization"]
for i, name in enumerate(extra, 5):
    requests.append({"id": i, "method": "tools/call", "params": {"name": name, "arguments": {}}})
payload = "".join(json.dumps(dict(item, jsonrpc="2.0")) + "\n" for item in requests)
result = subprocess.run([binary, "--mcp"], text=True, input=payload, capture_output=True,
                        check=True, timeout=60)
init, tools, data, denied, *reports = [json.loads(line) for line in result.stdout.splitlines()]
assert init["result"]["protocolVersion"] == "2025-06-18"
with (binary.parents[1] / "Info.plist").open("rb") as info:
    assert init["result"]["serverInfo"]["version"] == plistlib.load(info)["CFBundleShortVersionString"]
assert [t["name"] for t in tools["result"]["tools"]] == ["codex_resource_summary", *extra]
assert all(t["annotations"]["readOnlyHint"] for t in tools["result"]["tools"])
memory, tips, simulation = [json.loads(x["result"]["content"][0]["text"]) for x in reports]
assert set(memory) <= {"groupRSSBytes", "rendererRSSBytes", "systemSwapBytes", "rendererCount"}
assert tips and simulation["applied"] is False and simulation["requiresLocalConfirmation"] is True
assert set(simulation) == {"candidateFiles", "inputBytes", "blockedByProtection", "incomplete",
                           "clientsConfirmedIdle", "applied", "estimatedLogicalSavingsBytes",
                           "requiresLocalConfirmation", "guidance"}
assert not any(x in result.stdout for x in ["/Users/", "/Volumes/", ".jsonl", ".log", "rollout-", "Cookies", "cwd"])
summary = data["result"]["content"][0]["text"]
assert json.loads(summary).keys() == report.keys()
for raw in [summary, json.dumps(report)]:
    decoded = json.loads(raw)
    assert set(decoded) <= {"sample", "projects", "files", "unassigned", "skippedLinksOrMounts",
                            "indexAvailable", "topFiveBytes", "compressed", "renderRSS", "processes"}
    assert set(decoded["sample"]) <= {"id", "capacity", "free", "swap", "rss", "renders", "totals", "issues"}
    assert all(isinstance(value, int) for value in decoded["sample"]["totals"].values())
    assert not any(x in raw for x in ["/Users/", "/Volumes/", ".jsonl", "rollout-", "Cookies", "cwd"])
assert "error" in denied
print("OK · CLI and MCP stdio smoke tests")
