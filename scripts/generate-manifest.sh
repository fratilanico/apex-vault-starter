#!/usr/bin/env bash
# generate-manifest.sh - regenerate the file table in MANIFEST.md
#
# Part of the Memory Manifest Kit, adapted for this repository.
#
# Scans the knowledge files listed in the FILES block below and rewrites
# only the generated table between the BEGIN/END GENERATED markers in the
# manifest. The hand-written header (rules) and the Conflicts section above
# the markers are never touched. If the manifest does not exist, it is
# created from the SKELETON embedded at the bottom of this script.
#
# Sizes and dates come from stat, never typed by hand. Descriptions come
# from each file itself (frontmatter summary, else first heading plus first
# prose line). Canonical-home assignments are read off what the files
# declare about themselves: the CANONICAL map is maintained as files are
# added.
#
# BEFORE FIRST RUN, EDIT THE TWO MARKED BLOCKS:
#   1. MANIFEST path and the FILES scan list.
#   2. The CANONICAL map (path relative to the repo root -> what that file
#      is the single home for).
#
# Rerunnable: bash scripts/generate-manifest.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT

exec python3 - "$@" <<'PYEOF'
import os, re, sys
from datetime import datetime

ROOT = os.environ["REPO_ROOT"]

# === EDIT BLOCK 1: manifest location and scan list ========================
MANIFEST = os.path.join(ROOT, "memory", "MANIFEST.md")

def md_files(*dirs):
    out = []
    for d in dirs:
        full = os.path.join(ROOT, d)
        if os.path.isdir(full):
            out += sorted(os.path.join(full, f) for f in os.listdir(full)
                          if f.endswith(".md"))
    return out

FILES = (
    [
        os.path.join(ROOT, "AGENTS.md"),
        os.path.join(ROOT, "CLAUDE.md"),
        os.path.join(ROOT, "README.md"),
        os.path.join(ROOT, "vault", "00-START-HERE.md"),
    ]
    + md_files("vault/KnowledgeBriefs")
)
# ==========================================================================

# === EDIT BLOCK 2: canonical-home map =====================================
# Keyed by path relative to the repo root. Each entry states what the file
# is the single home for. Write these from what the files declare about
# themselves. Files not listed get "Not designated."
CANONICAL = {
    "AGENTS.md": "Agent operating rules for this repo, including memory-manifest retrieval discipline. Not a fact home for vault or product figures.",
    "CLAUDE.md": "Claude session-start protocol, apex-vault MCP tool usage, and the KnowledgeBrief writing template.",
    "README.md": "Human setup guide for APEX Vault Starter: requirements, Windows install steps, vault folder layout, usage prompts, and troubleshooting.",
    "vault/00-START-HERE.md": "Vault welcome note: the 14 folder purposes and how a user starts working with Claude in the vault.",
    "vault/KnowledgeBriefs/KB-2026-03-22-4d-qa-methodology.md": "4D QA methodology: four quality planes, wave-hook gate, anti-patterns, and permanent QA rules from the 2026-03-22 session.",
    "vault/KnowledgeBriefs/KB-2026-03-22-arasaac-id-verification.md": "ARASAAC pictogram ID verification: GET-not-HEAD rule, verification pattern, and the 2026-03-22 incident detail.",
    "vault/KnowledgeBriefs/KB-2026-03-22-leerspoor-session-index.md": "Index and dated history of the 2026-03-22 Leerspoor W4-W7 session artifacts (skills, briefs, tools, waves, FDRP, BDD). Index/history, not a live fact home.",
    "vault/KnowledgeBriefs/KB-2026-03-22-placeholder-labels-pipeline.md": "Pipeline content-label rule: user-facing generated text must be real labels; placeholder detection and prevention.",
    "vault/KnowledgeBriefs/KB-2026-03-22-progress-bar-aria.md": "Progress-bar accessibility rule: every role=progressbar needs an aria-label; component and verification patterns.",
    "vault/KnowledgeBriefs/KB-2026-03-22-role-guard-profiles-table.md": "Role-guard rule: query the profiles table for role; never trust user_metadata.role. Incident detail and middleware pattern.",
    "vault/KnowledgeBriefs/KB-2026-03-22-touch-targets-zml.md": "ZML/SBO touch-target rule (>= 44px), WCAG basis, violations found, and CSS/verification patterns.",
}
# ==========================================================================

def describe(path):
    """One-line description derived from the file itself: frontmatter summary
    if present, else the first heading plus the first prose line."""
    with open(path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    m = re.search(r'^summary:\s*"?(.*?)"?\s*$', text, re.M)
    if m and m.group(1):
        return m.group(1).strip()
    lines = [ln.strip() for ln in text.splitlines()]
    heading = next((ln.lstrip("# ").strip() for ln in lines if ln.startswith("#")), "")
    prose = ""
    for ln in lines:
        if not ln or ln.startswith("#") or ln.startswith("<!--") or ln.startswith("---") \
           or ln.startswith("_") or ":" in ln[:14] and ln.split(":")[0] in (
               "display_name", "first_name", "last_name", "rank", "updated",
               "type", "title", "created", "date", "project", "tags", "severity"):
            continue
        prose = ln
        break
    desc = (heading + ": " + prose) if heading and prose and prose not in heading else (heading or prose)
    desc = re.sub(r'\s+', ' ', desc).strip()
    return (desc[:197] + "...") if len(desc) > 200 else desc

def main():
    rows = []
    for path in FILES:
        if not os.path.exists(path):
            continue
        rel = os.path.relpath(path, ROOT)
        st = os.stat(path)
        size = st.st_size
        size_s = f"{size} B" if size < 1024 else f"{size/1024:.1f} KB"
        mtime = datetime.fromtimestamp(st.st_mtime).strftime("%Y-%m-%d")
        desc = describe(path).replace("|", "/")
        canon = CANONICAL.get(rel)
        if canon is None:
            canon = "Not designated."
        rows.append(f"| `{rel}` | {size_s} | {mtime} | {desc} | {canon} |")

    table = ["| File | Size | Modified | What it holds | Canonical home for |",
             "| --- | --- | --- | --- | --- |"] + rows
    generated = "\n".join(table) + "\n"
    stamp = f"\n_Table generated {datetime.now().strftime('%Y-%m-%d %H:%M')} by `generate-manifest.sh`; {len(rows)} files. Do not edit the table by hand._\n"

    begin, end = "<!-- BEGIN GENERATED TABLE -->", "<!-- END GENERATED TABLE -->"
    if os.path.exists(MANIFEST):
        with open(MANIFEST, encoding="utf-8") as fh:
            content = fh.read()
        if begin in content and end in content:
            pre, rest = content.split(begin, 1)
            _, post = rest.split(end, 1)
            content = pre + begin + "\n" + generated + stamp + end + post
        else:
            content = content.rstrip() + "\n\n" + begin + "\n" + generated + stamp + end + "\n"
    else:
        os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
        content = SKELETON.replace("%%TABLE%%", begin + "\n" + generated + stamp + end)

    with open(MANIFEST, "w", encoding="utf-8") as fh:
        fh.write(content)
    print(f"Wrote {MANIFEST} with {len(rows)} files.")

SKELETON = """# Memory manifest

Index of the knowledge corpus: what each file holds, which facts it is the
canonical home for, its size and its last-modified date. Sizes and dates are
generated by the manifest generator script; rerun it after adding or
renaming knowledge files. Everything outside the generated table markers is
hand-written and survives regeneration.

## Rules

- **Canonical home:** each volatile fact (budgets, prices, counts, statuses)
  lives in exactly one canonical file, named in the table below. Other files
  point to that home instead of restating the value.
- **Superseding:** when a value changes, it is replaced in its canonical home
  only. Copies elsewhere are pointers, not second sources.
- **Freshness:** when two files disagree, the newest dated canonical entry
  wins. Do not average the two and do not silently pick one.
- **Conflicts:** a disagreement between files is recorded in the Conflicts
  section below, with both file names, for the human to resolve. It is never
  resolved silently by the agent who finds it.
- **Retrieval:** read this manifest first, then search, then a file's
  "Current state" header, and read a whole file only when the task needs
  its history.

## Conflicts

None recorded yet. When two files state the same fact differently, add an
entry here naming both files and the fact in question.

%%TABLE%%
"""

if __name__ == "__main__":
    main()
PYEOF
