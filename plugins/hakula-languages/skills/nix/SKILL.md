---
name: nix
description: Write and review Nix code. Use when a task touches a `.nix` file.
on-files: ['**/*.nix']
user-invocable: false
---

# Nix

## Function arguments

- **Declare only the arguments the function uses, and accept `...` only when the caller passes a broader argument set**, as the module system does, so `callPackage` targets and other helpers reject unexpected arguments. Keep open record patterns where accepting additional fields is part of the contract.
- **Lay out a file's top-level argument set one argument per line**, even when the formatter would fit it on one, so adding an argument is a one-line diff.
- **In call argument sets**, `specialArgs` included, pass the arguments in the callee's declared order.

Diff `nix-instantiate --parse <file>` before and after reordering. Because the parser sorts attributes, formals, and `inherit` names, an empty diff confirms a pure reordering.

## Style

- **Attribute names**: quote a name only when Nix requires it, in sets and access paths alike.
- **Option lists**: separate options in Nix lists with a blank line so each reads and diffs as a unit, and keep environment transformations in their order. For long GNU-style CLI flag lists, especially with conditional flags, generate the list with `lib.cli.toCommandLineGNU {}` (or `lib.cli.toCommandLineShellGNU {}` when a shell string is needed) so flag attributes stay declarative without `++ lib.optionals` splicing, reserving manual lists for short lists, order-sensitive flags, or positional arguments.
- **Module option descriptions**: keep each `description` short enough to fit on one line where the meaning allows, matching comparable modules. When one must span lines, tighten the wording until no single word sits alone on the last line.
- **Format generators**: bind `pkgs.formats.json {}`, `pkgs.formats.yaml {}`, and `pkgs.formats.toml {}` as `json`, `yaml`, and `toml` before calling `generate`, including a single use, so the format definition is separate from the generated content.
- **Shell escaping**: bind `esc = lib.escapeShellArg;` in `let` blocks that escape shell arguments across interpolations, so shell strings stay concise and consistently escaped.
- **Path joins**: join Nix paths with `lib.path.append`, because it validates relative subpaths, preserves Nix path values without copying the whole base directory into the Nix store, and handles slashes automatically. Avoid `+` and `"${base}/..."` string interpolation for joining paths.
- **Directory modules**: treat every multi-file Nix subdirectory as a module that exposes its public entry point through `default.nix`, keeping its internal layout behind that boundary. Import multi-file subdirectories only through their directory path (`import ./subdir`).
- **Package customization**: put nontrivial overrides and patches in dedicated package files, leaving callers to select the package. Keep a simple attribute override inline when it reads clearly. Before adding a patch or suppressing a diagnostic, establish the concrete upstream defect and use a maintained package that fixes it when available.
