# AGENTS.md — APEX Vault Starter

Operating notes for AI agents (Claude Code, Codex, Grok, Cursor) working in this repository.

Claude-specific vault protocol lives in `CLAUDE.md`. Human setup lives in `README.md`. Vault notes live under `vault/`.

## Memory structure and retrieval
- Start unfamiliar work from the memory manifest (`memory/MANIFEST.md`): it indexes the knowledge files (path, size, date, contents) and names which file is the canonical home for each volatile fact. Rerun the manifest generator (`bash scripts/generate-manifest.sh`) after adding or renaming knowledge files.
- Search first: check the manifest and your memory search / grep, then read a file's "Current state" header; read a whole topic file only when the task needs its history.
- Canonical-home rule: each volatile fact (budgets, prices, counts, statuses) lives in exactly one file, named in the manifest; other files point to it instead of restating the value, and a superseded value is replaced in its home file only.
- Freshness rule: when two files disagree, the newest dated canonical home wins, and the conflict is flagged in the manifest's Conflicts section for the human, never silently averaged or repeated.
