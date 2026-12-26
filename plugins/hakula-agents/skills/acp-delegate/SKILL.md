---
name: acp-delegate
description: >-
  Delegate bounded tasks to configured ACP agents through acpx, including cross-model consultation
  and work in another repository.
compatibility: Requires acpx
---

# ACP Delegation

Use `acpx` to start or resume a configured ACP agent. Run `acpx config show` first to inspect `defaultAgent` and the `agents` that `~/.acpx/config.json` defines, and add a missing agent under `agents`. Names missing from `agents` fall through to acpx's upstream registry and may launch an unmanaged agent.

In the commands below, `<agent>` is a key defined under `agents` in `acpx config show`. For general delegation and cross-repository tasks, use the configured agent matching the launching assistant when present, falling back to `defaultAgent` when it is defined under `agents`. Choose a different configured agent when the task calls for cross-model consultation or review. If an agent fails with an authentication error, stop retrying it and either report the error or switch to another configured agent that still satisfies the task's requirements.

Delegates do not share your conversation, so provide the repository, relevant files, task scope, and expected result. Isolate parallel writers in separate worktrees or scope each delegate's staging and commits strictly to its assigned files without touching other uncommitted changes.

If `acpx` is missing, enter a Nix shell:

```bash
nix shell nixpkgs#nodejs_26
```

In that shell, replace `acpx` in the commands below with `npx --yes acpx@latest`. Keep an existing managed `acpx`, since its wrapper may supply assistant settings or authentication.

## Single task

`exec` runs in a disposable session. Use `--cwd` to select another checkout. Each prompt waits for a response up to the configured `timeout` that `acpx config show` reports, and `--timeout <seconds>` raises it for longer tasks.

```bash
acpx --cwd /absolute/path/to/repo <agent> exec \
  'Read src/auth/ and identify the token refresh race. Do not edit files.'
```

The delegate loads the selected checkout's project instructions and runs through the command its config entry names, with that command's authentication. Its tools and plugins retain their own configuration.

## Follow-up work

Named sessions retain context and are scoped to an agent and working directory. When running commands outside the current checkout, pass the same `--cwd` each time.

```bash
acpx <agent> sessions new --name auth-review
acpx <agent> -s auth-review 'Inspect src/auth/ for token refresh races.'
acpx <agent> -s auth-review 'Which test would expose the race?'
acpx <agent> sessions close auth-review
```

`acpx <agent> sessions list --local --filter-cwd .` lists local session records for the agent and directory without starting an adapter. Omit `--filter-cwd .` to include other directories. Plain `acpx <agent> sessions list` queries the agent's own session list when supported. acpx cannot attach to a session already open in a terminal or editor.

## Permissions and results

acpx approves read requests and prompts for all others, denying them when no interactive terminal is available. Use `--approve-all` only for delegated work that is already authorized. These policies apply only to permission requests sent through ACP, so they do not sandbox tools an assistant runs without asking. State the read-only scope explicitly in the prompt.

For structured output, pass `--format json --json-strict`. Exit code `3` means the wait limit expired. Verify the delegate's work before reporting completion.
