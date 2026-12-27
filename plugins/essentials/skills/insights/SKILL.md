---
name: insights
description: >-
  Analyze local coding-agent sessions incrementally to surface friction patterns, working habits,
  underused features, and concrete AGENTS.md or memory suggestions. Use when asked for session
  insights, workflow retrospectives, or usage patterns across recent sessions.
compatibility: Requires sqlite3 or Python 3 for oxide-code session databases
activation: on-demand
user-invocable: true
---

# Insights

Analyze local coding-agent sessions incrementally to surface recurring friction, collaboration habits, underused harness capabilities, and ready-to-adopt `AGENTS.md` or memory additions.

## Privacy and read-only access

- Never read configuration files such as `config.toml`, environment files, or secret stores.
- Open every SQLite database strictly read-only with URI `file:<path>?mode=ro`, and treat all session transcripts as read-only inputs.
- Store optional incremental caches and generated reports in a private cache directory, using `${XDG_CACHE_HOME:-~/.cache}/ox/insights/` for oxide-code or a harness-neutral path such as `${XDG_CACHE_HOME:-~/.cache}/agent-insights/` when analyzing other harnesses without oxide-code, and create directories with mode `0700` and files with mode `0600`.
- Omit any credentials or secret values observed in transcripts from cached facets and final reports.

## Session sources and eligibility

Inspect whichever local stores are present and match any harness, date window, or project path filter the user requests:

- **Claude Code**: Read local session transcripts under `~/.claude/projects/` or `$CLAUDE_CONFIG_DIR/projects/`.
- **Codex**: Read local session transcripts under `~/.codex/sessions/` or `$CODEX_HOME/sessions/`.
- **OMP**: Read local session transcripts under `~/.omp/agent/sessions/` or `$PI_CODING_AGENT_DIR/sessions/`.
- **oxide-code**: Read `${XDG_DATA_HOME:-~/.local/share}/ox/sessions.db` or a user-supplied `--session-db` path, plus optional `stats.db` at `$OX_STATS_DB` or `${XDG_STATE_HOME:-~/.local/state}/ox/stats.db`.

For oxide-code SQLite stores, inspect `sqlite_master` and `PRAGMA table_info(...)` before querying optional tables such as `compactions` and `usage_events` or optional columns such as `display`, `loaded_skills`, and `cost_micros`, since read-only mode cannot run migrations. Query `sessions`, `messages`, and `compactions` in `sessions.db` and `usage_events` in `stats.db`, interpreting `created_at` and `updated_at` as epoch milliseconds. For user messages, prefer non-empty text blocks from the `display.content` JSON block array when `display.kind == "user_prompt"`, falling back to text blocks in `content`.

Apply consistent eligibility rules across every source before computing metrics or extracting facets:

- Exclude child or subagent sessions, including rows where `parent_session_id IS NOT NULL` in oxide-code and subagent transcripts in other harnesses.
- Exclude tool-result-only `role = "user"` messages and background or subagent notification turns when counting qualifying user turns, and skip trivial sessions with fewer than 2 qualifying user turns.
- Honor any user-requested date window or project path filter, and default to a bounded recent window or confirm scope before scanning when local history spans many projects, harnesses, or months.

## Workflow

1. **Discover sources and run a read-only scan**: Locate available session stores matching the requested scope and compute deterministic metrics across eligible sessions:

   - Eligible session count and project distribution
   - Models used, tool usage, and tool error rates
   - Context compactions, session durations, and overlapping sessions
   - Cost and turn latency when recorded by the source, such as `usage_events` in oxide-code's `stats.db`

   If zero eligible sessions match the scope, report the empty result and stop. Otherwise, compare eligible sessions against any existing facet cache to find sessions that lack a facet or changed since their last recorded `updated_at` timestamp or file modification time.

2. **Extract and cache session facets**: For each new or updated eligible session, read its user turns and tool outcomes to extract a compact structured facet:

   - Session goals and overall outcome
   - Recurring friction categories with brief concrete examples
   - Repeated user instructions or corrections
   - Observed user satisfaction and collaboration signals

   Write each facet to the private cache directory, keyed by session ID and last-updated timestamp so repeat runs stay incremental. When delegation is available, dispatch bounded batches of sessions to a fast read-only subagent for facet extraction.

3. **Synthesize and report**: Combine the deterministic metrics and all cached facets for the requested window into an actionable synthesis covering:

   - Project areas and outcomes
   - Working habits and collaboration style
   - What works well
   - Friction analysis grounded in concrete examples
   - Underused harness features that would address observed bottlenecks
   - Concrete `AGENTS.md` or memory additions ready to adopt

   Present a concise summary directly in your reply, noting the analyzed sources, date range, and any stores that were absent or skipped. Write the full Markdown report to the private cache directory when helpful or requested, and report its path.
