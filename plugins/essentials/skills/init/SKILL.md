---
name: init
description: >-
  Inspect a repository and create or update a concise AGENTS.md covering its layout, commands, and
  durable conventions. Use when initializing agent instructions for a project or refreshing an
  existing AGENTS.md after structural or workflow changes.
activation: on-demand
user-invocable: true
---

# Init

Inspect the repository and produce or update a concise root `AGENTS.md` that gives coding agents the durable context they need on every task. Ground every path, command, and convention in files actually present in the repository.

## Inspect the repository

Gather verified facts from the codebase before drafting:

- **Layout and boundaries**: Map top-level directories, primary modules or packages, entry points, and generated or vendored trees.
- **Tooling and commands**: Identify build, test, lint, format, and type-check commands from package manifests, task runners, lockfiles, and linter configuration.
- **CI and hooks**: Inspect workflow definitions, pre-commit hooks, and dev shell setup that define authoritative verification gates and environment assumptions.
- **Existing instructions**: Read root and nested `AGENTS.md`, `CLAUDE.md`, `README.md`, `CONTRIBUTING.md`, and any symlink or pointer connecting them.
- **Git conventions**: Check recent commit history and repository configuration for branch, commit, or release conventions maintainers expect.

Never invent commands or assume defaults from a framework name when the repository does not declare them.

## Decide what belongs in AGENTS.md

Keep the root `AGENTS.md` limited to durable rules that apply across tasks, and link to area-specific documentation for narrow or deep workflows.

Include:

- **Purpose and layout**: Summarize what the repository builds and map the top-level areas contributors navigate regularly.
- **Verification and workflow commands**: List exact build, test, lint, format, and targeted test commands backed by manifests or CI, plus required environment or hook setup.
- **Non-obvious invariants and conventions**: Record architectural boundaries, code generation steps, version or schema sync requirements, and style rules that automated tooling does not enforce.
- **Safety constraints**: State guardrails against destructive operations, secret exposure, unverified migrations, or breaking contracts with downstream consumers.

Omit:

- **Manifest and tree dumps**: Skip file-by-file inventories, symbol lists, and dependency tables already readable from manifests and source trees.
- **Generic or volatile prose**: Skip generic engineering advice, standard language idioms, and volatile counts or roadmap items that drift quickly.
- **Historical narrative**: Skip change history and rationale for removed designs unless a past constraint still governs current work.

## Create or update

- **Creating a new file**: Match the repository's documentation style and keep the file compact enough to read in full on every session. Add a nested `AGENTS.md` only when a subdirectory has genuinely distinct tooling or rules that do not apply to the rest of the repository.
- **Updating an existing file**: Read the current `AGENTS.md` completely first. Preserve valid project-specific rules, terminology, and structure, revising only stale paths, outdated commands, or missing durable conventions. Keep custom sections intact unless they contradict the current repository.
- **Parallel instruction files**: Respect any existing relationship between `AGENTS.md` and files such as `CLAUDE.md`, including symlinks or pointer files, without duplicating the same rules across copies. When a repository already has a standalone harness instruction file such as `CLAUDE.md` and no `AGENTS.md`, ask the maintainer whether to update that file in place or introduce `AGENTS.md` with a symlink or pointer file so the harness does not silently ignore `AGENTS.md`.

## Verify and review

Verify every cited path, file name, and command against the repository before finishing. Run lightweight read-only checks when practical to confirm non-obvious commands exist, and disclose any command you could not run.

Review the complete diff to confirm that no valid existing rule was dropped and that every added line earns its place across routine tasks. Summarize the changes clearly and highlight any inferred convention or ambiguous area for the maintainer to confirm.
