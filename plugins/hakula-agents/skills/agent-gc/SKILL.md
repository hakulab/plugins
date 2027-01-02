---
name: agent-gc
description: >-
  Reclaim disk space from coding-agent tool outputs, media, scratch directories, and stale local
  workspace entries while preserving transcripts, memory, databases, and active sessions. Use when
  asked to clean assistant state, shrink bloated agent directories, or prune dead project paths.
compatibility: Requires Nushell
---

# Agent Garbage Collection

Measure assistant state directories, preview candidate removals, and reclaim ephemeral space while keeping durable data and active sessions intact.

If `nu` is missing, enter a Nix shell:

```bash
nix shell nixpkgs#nushell
```

## Preserve

Keep these files and paths untouched during every cleanup pass:

- **Transcripts and token accounting**: Preserve these paths so usage trackers and activity reports remain accurate:

  - `~/.claude/projects/**/*.jsonl` (including `subagents/*.jsonl`)
  - `~/.codex/{archived_sessions,sessions}/**/*.jsonl*`
  - `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/*.md`
  - `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/.system_generated/logs/transcript*.jsonl`
  - `~/.gemini/{antigravity,antigravity-cli}/conversations/*.pb`
  - `~/.omp/agent/sessions/**/*.jsonl`

- **Durable state and databases**: Preserve `~/.local/share/agent-memory` and every SQLite database file matching `*.sqlite*` or `*.db*` so persistent memory and local indexes survive cleanup.

- **Active work and external mounts**: Preserve anything modified within the last 24 hours so live sessions remain undisturbed, and keep workspace paths under `/Volumes/`, `/media/`, or `/mnt/` since unmounted external volumes look missing.

## Measure

Run `du -sh` across the main assistant state directories below to locate the largest buckets (skipping small caches unless the user asks), and inspect each workspace registry for missing local directories:

| Assistant   | State directory                                 | Workspace registry                                              |
| ----------- | ----------------------------------------------- | --------------------------------------------------------------- |
| Antigravity | `~/.gemini/{antigravity,antigravity-cli}/brain` | `~/.gemini/antigravity-cli/settings.json` (`trustedWorkspaces`) |
| Claude Code | `~/.claude/projects`                            | `~/.claude.json` (`projects`)                                   |
| Codex       | `~/.codex`                                      | `~/.codex/config.toml` (`[projects]`)                           |
| OMP         | `~/.omp`                                        | None                                                            |

## Clean

Preview every candidate deletion and stale workspace entry with counts and sizes before changing anything, and wait for confirmation.

### Ephemeral tool outputs, media, and scratch

Target items older than the retention window (30 days by default) and outside the 24-hour guard:

- Remove detached large tool outputs stored outside session transcripts under `~/.claude/projects/*/*/tool-results/`.
- Only when a `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/` directory's newest file is older than the cutoff, remove its `.system_generated/steps/`, `.system_generated/tasks/`, `.user_uploaded/`, `scratch/`, and image or video media while keeping `.md` artifacts and `transcript*.jsonl`.
- Remove any other large ephemeral tool-output or media directory surfaced during [Measure](#measure) that stays outside the [Preserve](#preserve) invariants.

### Stale local workspace entries

Target entries pointing to missing local directories across the workspace registries listed in [Measure](#measure) while keeping the external mounts listed in [Preserve](#preserve). Run `nu --no-config-file <skill directory>/scripts/prune-workspaces.nu` with the script's absolute path to preview stale entries, then pass `--apply` after confirmation.

The script is strictly remove-only and deletes entries only when their local directory is missing. During `--apply`, it backs up each modified file under `${XDG_STATE_HOME:-~/.local/state}/agent-gc/<timestamp>-<pid>/` and writes updates atomically while preserving comments and formatting in `~/.codex/config.toml`. It then verifies the rewritten files, rolls back on failure, and removes the temporary backup once verification passes.

Close assistants writing affected registries before applying, or hand the user the exact apply command with the script's absolute path to run after exiting the active assistant.

## Verify and report

Re-run `du -sh` on every cleaned directory and confirm that all preserved paths remain intact. Report before-and-after sizes, removed item counts and bytes, pruned workspace entries, and preserved items.
