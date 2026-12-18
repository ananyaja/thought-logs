#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 \"commit message\"" >&2
  exit 1
fi

REPO_DIR="$HOME/thought-logs"
cd "$REPO_DIR"

python3 scripts/update_index.py

python3 - << 'PY'
import glob
import os
import re
import sys

broken_links = []
frontmatter_errors = []

md_files = sorted(
    p for p in glob.glob("**/*.md", recursive=True)
    if not p.startswith(".git/")
)

for path in md_files:
    base = os.path.dirname(path)
    with open(path, encoding="utf-8") as f:
        text = f.read()

    for i, line in enumerate(text.splitlines(), 1):
        for link in re.findall(r"\[[^\]]*\]\(([^)#]+)(?:#[^)]*)?\)", line):
            if link.startswith(("http://", "https://", "mailto:")):
                continue
            target = os.path.normpath(os.path.join(base, link))
            if not os.path.exists(target):
                broken_links.append(f"{path}:{i} -> {link} (expected {target})")

    if os.path.basename(path) == "README.md":
        continue

    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        frontmatter_errors.append(f"{path}: missing opening '---' frontmatter fence")
        continue

    end_idx = next((idx for idx, ln in enumerate(lines[1:], 1) if ln.strip() == "---"), None)
    if end_idx is None:
        frontmatter_errors.append(f"{path}: missing closing '---' frontmatter fence")
        continue

    fm_block = "\n".join(lines[1:end_idx])
    for field in ("title", "date"):
        if not re.search(rf"^{field}\s*:\s*\S+", fm_block, re.MULTILINE):
            frontmatter_errors.append(f"{path}: missing or empty '{field}' in YAML frontmatter")

if broken_links or frontmatter_errors:
    if broken_links:
        print("Broken relative markdown links detected; aborting publish:", file=sys.stderr)
        for item in broken_links:
            print(f"  {item}", file=sys.stderr)
    if frontmatter_errors:
        print("YAML frontmatter validation failed; aborting publish:", file=sys.stderr)
        for item in frontmatter_errors:
            print(f"  {item}", file=sys.stderr)
    sys.exit(1)
PY

if git diff --quiet && git diff --cached --quiet && [ -z "$(git ls-files --others --exclude-standard)" ]; then
  echo "No changes to commit."
  exit 0
fi

git add -A
git commit -m "$*"
git push
