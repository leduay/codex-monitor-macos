"""Synthetic patterns only. Never log matched content."""
import re
import runpy

scanner = runpy.run_path("Scripts/check_privacy.py")
detect = scanner["violations"]
assert "email" in detect(b"sample@" + b"example.org")
assert "local path" in detect(b"/Users/" + b"example")
assert "local path" in detect(b"/Volumes/" + b"example")
assert "key" in detect(b"ghp_" + b"x" * 30)
assert "credentials" in detect(b"Authorization: " + b"Bearer " + b"x" * 30)
assert "session" in detect(b'{"access_token":' + b'"test"}')
assert not detect(b"project@example.invalid")
for name in (b".env.local", b"tmp/one.sqlite-wal", b"example.jsonl.zst", b"data/report.json"):
    assert re.search(scanner["BLOCKED"], name, re.I)
print("OK · Privacy checks with synthetic values")
