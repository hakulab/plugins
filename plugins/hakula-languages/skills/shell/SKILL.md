---
name: shell
description: >-
  Write, review, and debug POSIX shell, Bash, and Zsh scripts. Use when a task touches a `.sh`,
  `.bash`, or `.zsh` file or shell behavior needs verification.
on-files: ['**/*.sh', '**/*.bash', '**/*.zsh']
user-invocable: false
---

# Shell

<!-- cspell:ignore xzvf -->

## Scripts

### Dialect and strict mode

- **POSIX `sh`**: use `#!/bin/sh` with `set -eu` for minimal portable scripts.
- **Bash**: use `#!/usr/bin/env bash` with `set -euo pipefail` when Bash extensions (`local`, arrays, `pipefail`, `[[ ]]`, or process substitution) are needed.

### Entry and help

- **Header**: limit the script header comment to its purpose and operating constraints.
- **Usage**: put CLI usage in a `usage()` heredoc (`cat <<'EOF'`) triggered by `-h` or `--help`, omitting duplicate `# Usage:` flag lists from the header comment.

### Order

- **Top-down structure**: order a script as shebang → header → `set` options → helper functions (callees before callers, since shells evaluate top-down) → argument parsing and entry dispatch.

### Quoting and safety

- **Quoting**: quote every variable expansion, including inside `[[ ]]`, `[ "$#" -gt 0 ]`, redirections (`>"$file"`), and scalar assignments (`mode="$1"`), unless word splitting or pattern matching is intended.
- **Fail fast**: reject unknown flags immediately with exit status `2`.
- **Function scope**: declare function-local variables with `local` in Bash functions so helpers do not overwrite caller state.

### Flags

- **Short flags**: use standard short flags for common commands, such as `rm -rf`, `mv -f`, `ls -a`, `curl -sSL`, and `tar -xzvf`, reserving long flags for less common or command-specific options whose meaning is not obvious from a single letter.

## Traps

- **POSIX `sh` vs Bash extensions**: `local`, indexed and associative arrays, `pipefail`, `[[ ]]`, and process substitution (`<(...)`) are Bash extensions that fail or behave differently under strict POSIX `/bin/sh` (`dash`). Keep `#!/bin/sh` scripts strictly POSIX.
- **`set -e` suppression**: `set -e` is disabled inside `if`, `while`, and `until` conditions, on the left side of `&&` or `||`, in negated commands (`! cmd`), and inside functions called from those contexts. Check exit status explicitly when a helper must abort on failure inside a conditional.
- **Command substitution masking exit codes**: `local x="$(cmd)"` and `export x="$(cmd)"` discard `cmd`'s exit status because `local` and `export` return 0. Declare `local x` on one line and assign `x="$(cmd)"` on the next.
- **Pipeline subshells**: in Bash and POSIX `sh`, `cmd | while IFS= read -r line; do ...; done` runs the `while` loop in a subshell, discarding variable updates once the pipeline ends. Redirect from a file, heredoc, or Bash process substitution (`while ...; do ...; done < <(cmd)`) when the loop must update outer state.

## Linting

Run `shellcheck` on executable scripts, and add `# shellcheck shell=bash` (or `sh`) at the top of sourced files without a shebang.
