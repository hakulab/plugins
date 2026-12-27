---
name: learn
description: >-
  Distill durable discoveries, user corrections, and repeatable workflows from a session into
  skills, repository instructions, or memory entries. Use when asked to capture lessons learned,
  turn a workflow into a skill, or record guidance that should persist across sessions.
activation: on-demand
user-invocable: true
---

# Learn

Capture durable lessons from the current session in the right long-term home so future sessions avoid repeating the same investigation or mistakes.

## Extract candidates

Review the conversation, tool results, and explicit user feedback for findings that stay useful across tasks:

- **Corrections and constraints**: Capture mistakes the user corrected, non-obvious invariants, destructive-action guards, and environment or codebase pitfalls that cost debugging time.
- **Repeatable workflows**: Capture multi-step procedures, verification routines, or domain workflows that recur across sessions.
- **Preferences and operational context**: Capture stable user preferences, workflow conventions, and cross-session environment notes.

Skip one-off task context, temporary state, speculative advice, and facts a reader can get directly from source code, tool output, or version history. Never record secret values or credentials.

## Inspect existing homes

Before proposing edits, read the existing instruction files, relevant skills, and stored memories for the affected scope. Check the repository's `AGENTS.md` or `CLAUDE.md` and any convention documents they route to, the project or user skill roots, and any available memory store such as the harness's built-in memory or `agent-memory`.

Merge related findings into an existing rule, skill, or memory entry whenever one already owns the topic. Tighten or amend stale guidance so each rule lives in one place without duplication.

## Route each lesson

Assign each candidate to the narrowest durable destination that matches its scope:

- **Repository instructions**: Project-wide commands, invariants, build or test pitfalls, and conventions that apply across tasks go in `AGENTS.md` or the area documentation it routes to.
- **Skills**: Repeatable multi-step procedures or domain workflows go in a new or updated `SKILL.md` in the appropriate project or user skill directory, following the repository's or harness's skill conventions.
- **Memory**: User preferences, environment context, and cross-session operational notes go in an available memory store such as the harness's built-in memory or `agent-memory`. When no memory store is available, fall back to the user's global instruction file or a local notes file suited to the harness and scope.

Keep every entry concise and actionable. State the goal behind a rule when no automated check enforces it so future sessions can apply it to new cases.

## Confirm and apply

Present the proposed additions or edits with their target destinations and brief rationales, then wait for confirmation before creating new skills or modifying durable shared instruction files unless the user already authorized those edits.

Apply the approved changes cleanly, matching the surrounding file's formatting and conventions. Report each file or memory entry created or updated, along with any candidates intentionally skipped.
