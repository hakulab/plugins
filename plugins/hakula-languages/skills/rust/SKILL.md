---
name: rust
description: Write and review Rust code. Use when a task touches a `.rs` file or a Cargo manifest.
on-files: ['**/*.rs', '**/Cargo.toml', '**/Cargo.lock']
user-invocable: false
---

# Rust

## Lints and safety

- **Suppressions**: refactor function signatures, types, or control flow to satisfy Clippy before suppressing a warning. When a lint exception is genuinely justified (such as a false positive or an unavoidable structural constraint), use `#[expect(lint, reason = "...")]` so an obsolete exception produces a warning. State why the code triggers the lint today.
- **Unsafe code**: follow the workspace's unsafe policy. Design unsafe abstractions around safety invariants, including state maintained by surrounding safe code. Document ownership, lifetime, and buffer constraints and any caller safety obligations.
- **Discarded values**: write `_ = expr` for an intentionally discarded value.

## Errors

- **Contracts**: keep errors structured when callers rely on their variants, methods, or stable public type. `thiserror::Error` supports structs as well as enums.
- **Context**: in application code already using `anyhow`, use `.context()` to identify the failed operation. Preserve the error boundaries callers already consume.
- **Panics**: reserve `expect()` for invariant failures, and state the invariant in its message.
- **Log events**: keep each `tracing` message constant and pass variable data as fields. Record an `anyhow` chain as `error = %format_args!("{e:#}")` and another `Display` value as `name = %value`.

## Visibility

Choose the narrowest visibility that serves supported callers. Use scoped visibility to express module boundaries, and preserve supported public library APIs even when no workspace crate calls them.

## Modules and imports

- **Module files**: put a module with children in `foo.rs` beside its `foo/` directory.
- **Import placement**: place `use` declarations at module scope, never inside function or block bodies.
- **Import groups**: follow nightly rustfmt's `group_imports = "StdExternalCrate"`. Put `std`, `core`, and `alloc` in the first group, external and workspace crates together in alphabetical order in the second, and `self::`, `super::`, and `crate::` paths in the third. Leave a blank line between groups.
- **Traits**: import a trait as `Trait as _` when only its methods are used, and by name when code names the trait, such as in a bound.

## Data

- **Serialization**: use `#[derive(Serialize, Deserialize)]` with serde attributes when derive covers the schema, avoiding hand-rolled JSON or structured serializers.
- **Optional fields**: omit `#[serde(default)]` on an ordinary `Option` field, since derived `Deserialize` reads a missing key as `None`. A field using `with` or `deserialize_with` may need an explicit default.
- **Boolean flags**: for `bool` fields that default to `false`, use `#[serde(skip_serializing_if = "std::ops::Not::not")]` to omit `false` values when serializing.

## Strings

- **Raw literals**: use a raw string when its content would otherwise need escaping, with the fewest `#` delimiters that work.

- **Multiline text**: when the project uses `indoc`, use `indoc!` for literals, `formatdoc!` for formatted text, and `writedoc!` with a writer to keep the content indented with its code.

- **Output lines**: keep each output line on one source line and start the opening quote on the `{` line (`{"\n` or `{r#"\n`). By default (including a trailing newline), put the closing quote and `}` together on one line at the outer base indent (`"}` or `"#}`). Put the closing quote at the end of the last content line and `}` on the next line at the outer base indent only when omitting the trailing newline is required. Never split a standalone closing quote and `}` onto separate lines, align `"` with the content, or put an opening or closing quote on its own indented line.

  ```rust
  // Default: includes a trailing newline (`"}` or `"#}` together on the base-indented line)
  let with_newline = indoc! {r#"
      first line
      "second" line
  "#};

  // Only when omitting the trailing newline is required
  let without_newline = indoc! {"
      first line
      last line"
  };
  ```

- **Captures**: capture format values inline by name, as in `{name}`. Bind an expression to a local named for its placeholder when it is not a plain identifier, so the template reads on its own.

- **Joined parts**: prefer collecting optional parts into a `Vec` and combining them with `.join()` over splicing leading-space or leading-comma fragments into format strings.

## Dependencies

- **Workspace**: in a Cargo workspace, declare dependency versions once under the root manifest's `[workspace.dependencies]` and reference them from member crates with `dep.workspace = true`.
- **Platform**: declare a platform-specific dependency under the narrowest `[target.'cfg(...)'.dependencies]` table that covers its uses.
