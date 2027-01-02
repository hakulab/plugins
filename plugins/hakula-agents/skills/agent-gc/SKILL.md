---
name: agent-gc
description: >-
  Reclaim disk space from coding-agent tool outputs, media, scratch directories, and stale local
  workspace entries while preserving transcripts, memory, databases, and active sessions. Use when
  asked to clean assistant state, shrink bloated agent directories, or prune dead project paths.
---

# Agent Garbage Collection

Measure assistant state directories, preview candidate removals, and reclaim ephemeral space while keeping durable data and active sessions intact.

## Preserve

Keep these files and paths untouched during every cleanup pass:

- **Transcripts and token accounting**: Preserve `~/.claude/projects/**/*.jsonl` including `subagents/*.jsonl`, `~/.codex/{archived_sessions,sessions}/**/*.jsonl*`, `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/*.md`, `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/.system_generated/logs/transcript*.jsonl`, `~/.gemini/{antigravity,antigravity-cli}/conversations/*.pb`, and `~/.omp/agent/sessions/**/*.jsonl` so usage trackers and activity reports remain accurate.
- **Durable state and databases**: Preserve `~/.local/share/agent-memory` and every SQLite database file matching `*.sqlite*` or `*.db*` so persistent memory and local indexes survive cleanup.
- **Active work and external mounts**: Preserve anything modified within the last 24 hours so live sessions remain undisturbed, and keep workspace paths under `/Volumes/`, `/media/`, or `/mnt/` since unmounted external volumes look missing.

## Measure

Run `du -sh` across the main assistant state directories at `~/.claude/projects`, `~/.codex`, `~/.gemini/{antigravity,antigravity-cli}/brain`, and `~/.omp` to locate the largest buckets, skipping small caches unless the user asks.

Inspect workspace registries for missing local directories by checking `projects` in `~/.claude.json`, `[projects]` in `~/.codex/config.toml`, and `trustedWorkspaces` in `~/.gemini/antigravity-cli/settings.json`.

## Clean

Preview every candidate deletion and stale workspace entry with counts and sizes before changing anything, and wait for confirmation.

- **Ephemeral tool outputs, media, and scratch**: Target items older than the retention window, 30 days by default, and outside the 24-hour guard.

  - Remove detached large tool outputs stored outside session transcripts under `~/.claude/projects/*/*/tool-results/`.
  - Only when a `~/.gemini/{antigravity,antigravity-cli}/brain/<id>/` directory's newest file is older than the cutoff, remove its `.system_generated/steps/`, `.system_generated/tasks/`, `.user_uploaded/`, `scratch/`, and image or video media while keeping `.md` artifacts and `transcript*.jsonl`.
  - Remove any other large ephemeral tool-output or media directory surfaced during Measure that stays outside the Preserve invariants.

- **Stale local workspace entries**: Target entries pointing to missing local directories, skipping paths under `/Volumes/`, `/media/`, and `/mnt/`.

  - **Trust and permission state files**: Never edit assistant trust or permission state files directly, including `projects` in `~/.claude.json`, `[projects."..."]` in `~/.codex/config.toml`, and `trustedWorkspaces` in `~/.gemini/antigravity-cli/settings.json`. Give the user a self-contained dry-run and apply command with a `.bak` backup and atomic replace to run themselves, preserving comments and formatting in `~/.codex/config.toml`.
  - **Other non-security registries**: For any workspace registry discovered during Measure that holds only non-security metadata, prune missing local entries with a `.bak` backup and atomic replace after confirmation.

## Verify and report

Re-run `du -sh` on every cleaned directory and confirm that all preserved paths remain intact. Report before-and-after sizes, removed item counts and bytes, preserved items, and any user-run command left for trust or permission files.
