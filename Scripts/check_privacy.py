"""Check the Git index or all reachable revisions without echoing matched data."""
import argparse
import re
import subprocess


def git(*args):
    return subprocess.check_output(["git", *args])


RULES = {
    "local path": rb"/(?:Users|Volumes|private/var/folders)/[^/\s\"'\\]",
    "key": rb"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----|(?:gh[pousr]_|github_pat_|sk-|xox[baprs]-)[\w-]{18,}|AKIA[A-Z0-9]{16}",
    "credentials": rb"https?://[^/\s:]+:[^/\s]+@|Authorization:\s*(?:Basic|Bearer)\s+\S{12,}",
    "email": rb"[\w.+-]+@(?!(?:users\.noreply\.github\.com|example\.invalid)(?![\w.-]))[\w.-]+\.[a-z]{2,}",
    "session": rb"rollout-\d{4}-\d\d-\d\dT|\"(?:access_token|refresh_token|session_token)\"\s*:\s*\"[^\" ]+",
}
BLOCKED = rb"(^|/)(\.env[^/]*|\.local|\.codex|AGENTS\.md|\.build|dist|Cookies|.*\.(?:log|jsonl?|sqlite|db|zst|zip|ips|har|key|pem|cmvault|dmg|app|png|jpe?g|mov|mp4|pdf|csv|patch|p12)(?:[-.].*)?)($|/)"


def violations(data):
    return {label for label, rule in RULES.items() if re.search(rule, data, re.I)}


def check(history):
    problems = set()
    seen = set()

    def inspect(oid, data):
        for label in violations(data):
            problems.add((oid[:10], label))

    def inspect_files(entries):
        for entry in entries.split(b"\0"):
            if not entry:
                continue
            info, name = entry.split(b"\t", 1)
            mode, kind, oid = info.split()
            if not history:  # git ls-files --stage
                oid = kind
            inspect(oid, name)
            if mode not in (b"100644", b"100755") or re.search(BLOCKED, name, re.I):
                problems.add((oid[:10], "excluded file or link"))
                continue
            if oid in seen:
                continue
            seen.add(oid)
            data = git("cat-file", "blob", oid)
            if b"\0" in data and name != b"Resources/Monitor.icns":
                problems.add((oid[:10], "unexpected binary"))
            inspect(oid, data)

    if history:
        for commit in git("rev-list", "--all").splitlines():
            inspect(commit, git("cat-file", "commit", commit))
            inspect_files(git("ls-tree", "-rz", commit))
        for ref in git("for-each-ref", "--format=%(objecttype) %(objectname) %(refname)").splitlines():
            kind, oid, name = ref.split()
            inspect(oid, name)
            if kind == b"tag":
                inspect(oid, git("cat-file", "tag", oid))
    else:
        inspect_files(git("ls-files", "--stage", "-z"))
    if not seen:
        raise SystemExit("No tracked files to review")
    for oid, reason in sorted(problems):
        print(oid.decode(), reason)
    print(f"{len(seen)} blobs checked, {len(problems)} findings")
    return bool(problems)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--history", action="store_true", help="include commits, tags and previous versions")
    raise SystemExit(check(parser.parse_args().history))
