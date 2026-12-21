---
name: code-layout
description: >-
  Lay out code for the reader and for one-line diffs. Use when writing, editing, or reviewing
  code or configuration in any language, including one-line edits, even when the request does
  not mention layout.
on-files: ['**/*']
on-tools: ['edit', 'write']
user-invocable: false
---

# Code Layout

Lay code out for the reader and for one-line diffs. Use the formatter by default, and keep the existing layout where a change would not clearly read better.

Apply the rules below by reading each construct. A layout sweep judges each site the same way, and a brief for one states the goal with the current layout as the default and asks for a before / after list. Settle an ambiguous case by judgment, since tightening a rule to cover it is the user's choice.

A code move preserves behavior while making any needed layout and ordering fixes in the same change. State that scope in the brief, and have review check the moved constructs and their tests against every rule in this guide, as well as the change's behavioral fidelity.

## Line breaks

- Wrap code and comments at the project's line limit for the language, counting the indent. Hand-wrap comments because formatters rarely reflow them, and rewrap moved comments toward that limit at their new indent depth. Keep existing breaks between complete sentences when the lines fit and reflowing would save no lines. Keep a one-line string literal and any table row holding one unbroken at any length.

- Keep each table row on one line.

- For an external call or argument list with two or more options (bare flags included), keep the command, subcommands, and positionals on the first line and put each option with its value on its own indented line in parser order. Keep a mode-selecting flag (`install -d`) with the command, keep a clustered bundle (`tar -czf`) whole, and nest pre-subcommand options under the command before the subcommand line. Keep a call with at most one option, and a builtin's switches, on one line.

- Start a wrapped command on a deeper line with its own options nested under it.

- Split an operator-joined argument expression the same way, keeping each parenthesized group and each negation with its test together.

- In a split call, put each redirection on its own line after the last option (keeping order-dependent redirections together) and put a trailing `&&` or `||` on its own line starting with the operator, like a pipeline stage. Keep both inline in a one-line call:

  ```bash
  git \
    -C "$repo" \
    log main..HEAD \
      --stat \
      --no-merges \
    > "$out" \
    && wc -l "$out"
  ```

- Give a data pipeline one stage per line, keeping a short accessor chain whole.

- Put each branch of a multi-branch construct on its own lines, except a short two-way choice between plain values that reads as a ternary and fits entirely inline.

## Blank lines and order

- Separate distinct blocks and sibling groups with a blank line, and keep closely related code and single-line siblings together. Where a long sequence's boundaries would otherwise blur, set off a multiline statement, field, or entry with blank lines, unless a related single-line sibling leads into it. A short set or list stays one block even when an entry spans a few lines.
- Once one branch holds a blank line, put a blank line between all branches.
- An entry added to an existing sequence follows the spacing and grouping its siblings use.
- Order parameters and fields for readability: group related items, put dependencies before dependents, fall back to alphabetical order, and let API and project conventions win.
- Place callers before their helpers and order sibling helpers by first call. Arrange sibling handlers in dispatch order, following the match arms when present. Keep their tests and those of sibling helpers in the same sequence as the functions they cover.
- Group tests by behavior in the order the code runs, and within each behavior put the normal case first, even where a guard checks an error case before it.

## Section banners

- Before adding code to a file with section banners, read the banners around the insertion point and place the code under the section that owns its concern, not after whatever code it happens to follow. Give a concern no section owns its own section.
- Keep each section banner title short and cohesive, naming one unifying concept. When a banner needs a list of items to describe its contents, split the code into focused sections or choose a higher-level umbrella name.

## Module layout

- Keep sibling modules consistent in structure so parallel code stays predictable to navigate: keep them cohesive in one file each, or split them uniformly by domain. Avoid splitting only one outlier or slicing a module mechanically by syntax role.

## Embedded code and text

- Keep scripts, standalone helper programs, test support programs, code templates, and substantial prompts in external files with their language's extension whenever possible, so formatters, linters, syntax highlighters, and tests can check them directly. Extract scripts from configuration, CI workflows, Nix expressions, skills, and inline CLI invocations (`bash -c`, `nu -c`, `python -c`), and reserve inline snippets for trivial one-line glue.
- Write multiline prompts, messages, and embedded documents with literal line breaks, indented with the code, and strip that indentation with the language's native support or a standard helper, keeping relative indentation. Escapes stay fine for delimiters and programmatic string operations.
