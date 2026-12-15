#!/usr/bin/env python3
"""Check stacks.yaml against the Terraform roots under infra/.

- Every root (a dir whose *.tf declares a `backend "s3"` block) is listed exactly once.
- Every catalog `path` starts with infra/, points at an existing root, and `kind` matches
  the path segment after infra/.
- Each backend `key` equals the entry's `state_key`, or by default
  115253169271/orcahouse/<path under infra/>/terraform.tfstate.

Stdlib only: the catalog is parsed with a minimal reader for its flat list-of-maps format.
"""

import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent
INFRA = ROOT / "infra"
PATH_PREFIX = "infra/"
KINDS = {"service", "workload", "shared"}
KEY_PREFIX = "115253169271/orcahouse"
BACKEND_RE = re.compile(r'backend\s+"s3"\s*\{(.*?)\n\s*\}', re.S)
KEY_RE = re.compile(r'^\s*key\s*=\s*"([^"]+)"', re.M)


def load_catalog(path: Path) -> list[dict]:
    entries, cur = [], None
    for raw in path.read_text().splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        m = re.match(r"^(- |  )(\w+):\s*(.*)$", line)
        if not m:
            sys.exit(f"stacks.yaml: cannot parse line: {raw!r}")
        lead, k, v = m.groups()
        if lead == "- ":
            cur = {}
            entries.append(cur)
        elif cur is None:
            sys.exit(f"stacks.yaml: field outside an entry: {raw!r}")
        cur[k] = v.strip().strip('"')
    return entries


def tracked_roots() -> dict[str, str | None]:
    """Map root path (relative to infra/) -> backend key, from git-tracked *.tf files."""
    out = subprocess.run(
        ["git", "ls-files", "*.tf"], cwd=INFRA, capture_output=True, text=True, check=True
    ).stdout.split()
    roots: dict[str, str | None] = {}
    for f in out:
        m = BACKEND_RE.search((INFRA / f).read_text())
        if m:
            key = KEY_RE.search(m.group(1))
            roots[str(Path(f).parent)] = key.group(1) if key else None
    return roots


def main() -> int:
    entries = load_catalog(ROOT / "stacks.yaml")
    roots = tracked_roots()
    errors = []

    counts = Counter(e.get("path") for e in entries)
    errors += [f"listed {n} times: {p}" for p, n in counts.items() if n > 1]
    errors += [
        f"root missing from stacks.yaml: {PATH_PREFIX}{r}"
        for r in sorted(roots)
        if f"{PATH_PREFIX}{r}" not in counts
    ]

    for e in entries:
        full = e.get("path")
        if not full:
            errors.append(f"entry without path: {e}")
            continue
        if not full.startswith(PATH_PREFIX):
            errors.append(f"path must start with {PATH_PREFIX}: {full}")
            continue
        p = full.removeprefix(PATH_PREFIX)
        if p not in roots:
            errors.append(f"not a Terraform root: {p}")
            continue
        kind = e.get("kind")
        if kind not in KINDS or p.split("/", 1)[0] != kind:
            errors.append(f"bad kind {kind!r} for {p}")
        if kind == "workload" and not e.get("workload"):
            errors.append(f"workload entry without workload name: {p}")
        want = e.get("state_key") or f"{KEY_PREFIX}/{p}/terraform.tfstate"
        if roots[p] != want:
            errors.append(f"backend key mismatch in {p}: {roots[p]!r} != {want!r}")

    for err in errors:
        print(f"ERROR: {err}", file=sys.stderr)
    if not errors:
        print(f"OK: {len(entries)} roots in stacks.yaml match infra/")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
