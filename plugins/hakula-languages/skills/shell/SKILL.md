---
name: shell
description: >-
  Write, review, and debug POSIX shell, Bash, and Zsh scripts and fixtures. Use when a task
  touches a `.sh`, `.bash`, or `.zsh` file or shell behavior needs verification.
on-files: ['**/*.sh', '**/*.bash', '**/*.zsh']
user-invocable: false
---

# Shell

## Scripts

### Choosing shell

- **Default to Nushell**: write helper scripts in Nushell by default. Use `.sh` only for scripts sourced or evaluated by another shell, thin `exec` wrappers, or minimal POSIX subprocesses and test fixtures that must not depend on `nu`.
- **Shell dialect**: prefer POSIX `#!/bin/sh` with `set -eu` for minimal subprocesses and test fixtures. Use `#!/usr/bin/env bash` with `set -euo pipefail` when arrays, `pipefail`, process substitution, or `[[ ]]` are needed.

### Headers and help

- **Standalone scripts**: use the 100-column `# ===...===` header banner (title, optional wrapped description separated by `# ===...===`, and closing `# ===...===`) with `# ---...---` inner section banners. Limit the header comment to the script's purpose and operating constraints.
- **Usage text**: put CLI usage in a `usage()` heredoc (`cat <<'EOF'`) triggered by `-h` or `--help`. Omit long single-line `# Usage:` flag lists from the header comment.
- **Test fixtures**: small fixtures (`tests/fixtures/*.sh`) omit the banner and carry at most a concise one-line purpose comment, or none when self-evident, letting `case "$1"` and the caller define the contract.

### Layout and order

- **Line limit**: wrap code and comments at 100 columns, counting the indent. Split long JSON payloads or command lines with `printf` or heredocs so they stay within the limit.
- **Formatting**: format scripts with `shfmt -i 2 -bn -ci` (two-space indent, binary operators at the start of continuation lines, indented `case` clauses).
- **Order**: structure a script as shebang → header → `set` options → helper functions (callees before callers) → argument parsing and entry dispatch.

### Quoting and safety

- **Quoting**: quote every variable expansion, including inside `[[ ]]`, `[ "$#" -gt 0 ]`, redirections (`>"$file"`), and scalar assignments (`mode="$1"`), unless intentional word splitting or glob and pattern matching is required.
- **Fail fast**: reject unknown flags and modes immediately, exiting with status `2` for usage errors.
- **Function scope**: declare function-local variables with `local` in Bash functions so helpers do not overwrite caller state.

## Traps

- **POSIX `sh` vs Bash differences**: `local`, indexed and associative arrays, `pipefail`, `[[ ]]`, and process substitution (`<(...)`) are Bash extensions that fail or behave differently under strict POSIX `/bin/sh` (`dash`). Keep `#!/bin/sh` scripts strictly POSIX.
- **`set -e` suppression**: `set -e` is disabled inside `if`, `while`, and `until` conditions, on the left side of `&&` or `||`, in negated commands (`! cmd`), and inside any function called from those contexts. Check exit status explicitly when a helper must abort on failure inside a conditional.
- **Command substitution masking exit codes**: `local x="$(cmd)"` and `export x="$(cmd)"` discard `cmd`'s exit status because `local` and `export` return 0. Declare `local x` on one line and assign `x="$(cmd)"` on the next.
- **Pipeline subshells**: in Bash and POSIX `sh`, `cmd | while IFS= read -r line; do ...; done` runs the `while` loop in a subshell, discarding variable updates once the pipeline ends. Redirect from a file, heredoc, or Bash process substitution (`while ...; do ...; done < <(cmd)`) when the loop must update outer state.

## Linting and formatting

Run `shellcheck` and `shfmt -i 2 -bn -ci` on every executable `.sh` file, including test fixtures when repository hooks exclude `fixtures/`.
