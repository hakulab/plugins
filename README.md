# plugins

[![CI](https://github.com/hakulab/plugins/actions/workflows/ci.yml/badge.svg)](https://github.com/hakulab/plugins/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![WakaTime coding time for plugins](https://wakapi.hakula.xyz/api/badge/Hakula/interval:any/project:plugins?label=wakatime)

Hakula's agent skills, packaged as plugins for Claude Code, Codex, OMP, and [oxide-code](https://github.com/hakulab/oxide-code).

## Plugins

Local plugins in the `hakula-plugins` marketplace live under `plugins/<plugin>/skills/` as self-contained [Agent Skills](https://agentskills.io/specification) directories, where each skill's `compatibility` field names the tools it needs. The marketplace also includes the external [`agent-memory`](https://github.com/hakulab/agent-memory) plugin, which provides a local Markdown memory store, MCP server, hooks, and skills.

| Plugin             | Skills                                                                                                 |
| ------------------ | ------------------------------------------------------------------------------------------------------ |
| `essentials`       | `debug`, `grill-me`, `handoff`, `init`, `insights`, `learn`, `plan`                                    |
| `hakula-workflow`  | `clean-gone`, `code-layout`, `git-workflow`, `release`, `review`                                       |
| `hakula-languages` | `nix`, `nushell`, `rust`, `shell`, `typescript`                                                        |
| `hakula-tools`     | `ast-grep`, `browser-debugging`, `cspell`, `disk-cleanup`, `find-docs`, `frontend-design`, `read-pdfs` |
| `hakula-agents`    | `acp-delegate`, `agent-gc`, `harness-repair`, `model-delegation`                                       |
| `agent-memory`     | `memory-dream`, `memory-migrate`                                                                       |

`essentials` is standalone and provides unopinionated general-purpose skills suitable for any user, while the `hakula-*` plugins encode opinionated conventions and can be installed on demand. Several skills in the `hakula-*` plugins refer to `hakula-workflow` skills by name, so install `hakula-workflow` alongside any other `hakula-*` plugin.

## Install

When a skill like `init` or `insights` shares a name with a built-in client command, invoke it through the client's plugin or skill syntax, such as `/essentials:init` in Claude Code or `$init` in Codex.

### Claude Code

Add the marketplace and install a plugin:

```bash
claude plugin marketplace add hakulab/plugins
claude plugin install essentials@hakula-plugins
```

Fetch marketplace changes and apply them to the installed plugin:

```bash
claude plugin marketplace update hakula-plugins
claude plugin update essentials@hakula-plugins
```

### Codex

Add the marketplace and install a plugin:

```bash
codex plugin marketplace add hakulab/plugins
codex plugin add essentials@hakula-plugins
```

Fetch marketplace changes and refresh the installed plugins:

```bash
codex plugin marketplace upgrade hakula-plugins
```

### OMP

Add the marketplace and install a plugin:

```bash
omp plugin marketplace add hakulab/plugins
omp plugin install essentials@hakula-plugins
```

Fetch marketplace changes and upgrade the installed plugins:

```bash
omp plugin marketplace update
omp plugin upgrade
```

### oxide-code

oxide-code uses `ox` as its CLI, config, and data directory name. Install a plugin or individual skills with one of these approaches:

- **Explicit `package_roots`**: Clone `hakulab/plugins` and add one or more plugin directories to `package_roots` in `${XDG_CONFIG_HOME:-~/.config}/ox/config.toml`, since `ox` discovers `<package_root>/skills` and reads each plugin's `package.toml`:

  ```toml
  package_roots = ["/path/to/plugins/plugins/essentials"]
  ```

- **Auto-discovered resource packages**: Each local plugin includes a native `package.toml` manifest, so linking or copying a plugin directory such as `plugins/essentials` into `${XDG_DATA_HOME:-~/.local/share}/ox/packages/<name>` lets `ox` discover it automatically without editing `config.toml`. With Home Manager, link a plugin directory through `xdg.dataFile`:

  ```nix
  xdg.dataFile."ox/packages/essentials" = {
    source = "${inputs.plugins}/plugins/essentials";
    recursive = true;
  };
  ```

- **Individual skills or Nix `lib.skills`**: Link or copy skill directories from `plugins/<plugin>/skills/` into `~/.agents/skills` or `${XDG_CONFIG_HOME:-~/.config}/ox/skills`, or link `inputs.plugins.lib.skills` through Nix as shown in [Nix](#nix).

### Nix

The flake exports `lib.skills`, which maps each local skill name under `plugins/` to its directory with the tests and stubs left out. A Home Manager module can link those skills into a client's skills directory:

```nix
plugins = {
  url = "github:hakulab/plugins";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

```nix
home.file = lib.mapAttrs' (
  name: source: lib.nameValuePair ".claude/skills/${name}" { inherit source; }
) inputs.plugins.lib.skills;
```

Replace `.claude/skills/${name}` with the target client's skills directory, such as `.agents/skills/${name}` or `.config/ox/skills/${name}` for oxide-code. Because `lib.skills` exports all local skills without a plugin namespace, check for built-in command name collisions when flattening them into `.claude/skills/`.

## Development

[`AGENTS.md`](AGENTS.md) is the contributor entry point for people and coding agents alike.

## License

Copyright (c) 2026 [Hakula](https://hakula.xyz). Licensed under the [MIT License](LICENSE).
