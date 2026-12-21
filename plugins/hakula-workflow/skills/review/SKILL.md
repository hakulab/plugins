---
name: review
description: >-
  Review a repository, pull or merge requests, branches, commit ranges, or local changes from first
  principles for conventions, simplicity, design, correctness, tests, documentation, and security.
  Use for code review and audit requests, including requests to fix the findings or merge the
  reviewed PRs / MRs.
---

# Review

Find every issue a careful maintainer would want fixed, and support each finding with evidence. Reviews are read-only unless the request also asks for fixes or a merge, as [Choose the mode](#choose-the-mode) explains.

## Select the target

Infer the target from the request and conversation. Ask only if it remains ambiguous:

- **Nothing named**: Review the work at the center of the conversation (an active PR / MR or recent changes). Otherwise, review the current branch's open PR / MR or, if there is none, the entire repository at the checked-out revision, including uncommitted and untracked files.
- **PR / MR number or URL**: Review its metadata and diff using `gh pr view` / `gh pr diff` or `glab mr view` / `glab mr diff`, including the source and target repositories, branches, and head commit.
- **Branch**: Review its open PR / MR, if one exists. Otherwise, compare it with the intended remote's default branch, identified from branch tracking and repository configuration without assuming `origin`.
- **All open PRs / MRs**: Review each one separately.
- **Commit range or uncommitted work**: Review the specified range or the staged, unstaged, and untracked changes. Keep those change groups separate when staging affects their meaning.

For a branch comparison, refresh the relevant remote refs, then use `git merge-base` and `git diff <base>...HEAD`. When other agents share the ref store, skip the refresh, since a fetch moves `origin/*` under every agent, and instead pin the PR / MR head SHA and read files through `git show <sha>:<path>`. If tools must run against a PR / MR head that differs from the checkout, use a separate worktree and leave the current one untouched. If fetching fails, state which revision you reviewed.

## Load the instructions

Apply the global instructions, the repository's `AGENTS.md` / `CLAUDE.md` files, including nested files for touched paths, and every convention document they reference for the affected areas. Treat project review sections as additional criteria. Repository rules for review format and severity take precedence over this skill's defaults. Before a whole-repository review, also read the open issues and PRs / MRs.

## Review each dimension

The coordinator ensures that the review covers every dimension and perspective below. Each delegated reviewer applies only its [assigned lens](#fan-out-and-verify) to its target.

A whole-repository review covers existing code and design, so challenge choices that a better design could replace. A diff review also covers the code around the change: read each touched file in full, review its callers, siblings, and touched modules for defects, and propose more concise or elegant designs there even when one takes a large refactor. Trace every changed contract through its callers, tests, configuration, and documentation. For DRY, consistency, and integration checks, include sibling repositories the project integrates with, such as downstream consumers checked out nearby.

- **Conventions**: Every rule in the loaded instructions, checked against the complete changed construct.
- **Simplicity**: Unnecessary abstractions, speculative configurability, passthrough or derivable arguments, hard-coded values that belong in configuration or an input, dead code, and logic with a shorter idiomatic form.
- **DRY**: Logic duplicated across modules or related repositories that an extraction would remove.
- **Cross-file consistency**: Parallel types, files, and modules that differ in structure, naming, ordering, or derived traits.
- **Ordering and grouping**: The order of fields, parameters, match arms, imports, tests, sections, and documentation bullets, and their blank-line grouping, judged by semantic relationships and project conventions with alphabetical order as the fallback. Reviews often miss this, so check every changed group explicitly.
- **Comments and prose**: Comments, docstrings, and documentation that restate code, narrate history, exceed the constraint they explain, have gone stale, or break the writing rules. Check line wrapping and section banners. Flag parenthetical enumerations that restate fields, methods, variants, or inferable examples, and hard-coded volatile counts in prose, comments, or docs.
- **Idioms and existing primitives**: Non-idiomatic language or standard library use, and handwritten logic that a dependency, framework primitive, or established library already provides.
- **Correctness and error handling**: Broken assumptions across callers and state transitions, silent or overly broad error catches, and fallbacks that hide failures.
- **Types, invariants, and API surface**: Invalid states the API permits, construction paths that bypass invariants, and visibility broader than callers need.
- **Tests**: Missing tests for a concrete regression risk or a non-obvious contract that existing coverage does not protect, tests that guard neither or that another test subsumes, inline test programs in embedded strings, per-case fixtures that a table-driven test would merge, assertions that would pass despite a plausible bug, and real personal data in fixtures.
- **Documentation**: README feature lists, roadmaps, layout trees, and usage instructions the target makes inaccurate, and user-facing docs that include implementation detail or outgrow their sibling entries. Flag reference documentation and crate or module headers that restate struct fields, enum variants, method inventories, manifest or dependency lists, or internal implementation steps inferable from canonical source files.
- **Security and secrets**: Secret exposure, authorization boundaries, injection from untrusted input, and destructive behavior.
- **Dependencies, CI, release, and deployment**: Dependency downgrades, dropped build outputs, and versions or pins that drift between packages and downstream consumers. Exercise the affected build, packaging, and publish paths without relying on stubbed tests. For a deployed site, check the preview deployment before merge and production after it.

Apply these perspectives within their assigned lenses:

- **Removed behavior**: For each deleted or moved line, name the invariant it upheld and identify what upholds it now.
- **Consumers across boundaries**: For each new or changed type, variant, message, flag, or default, find every consumer, including dispatch points outside the diff that might silently drop it.
- **History**: Check `git log` and `git blame` for touched lines, along with earlier review comments on the same files, to identify constraints the change might break.
- **Altitude**: Check whether a fix addresses the root cause at the right depth or only patches a symptom. Flag workarounds that get checks passing: skipped, ignored, or platform-gated tests that could be made hermetic, retries or sleeps, suppressions that hide real problems (`|| true`, `continue-on-error`, ignore and allowlist entries), and special cases for specific commits or data. Name the root cause and the fix at the layer that owns it.
- **Mechanical rule compliance**: Flag formatting distortions, redundant wrappers, or extra workarounds introduced to satisfy a literal reading of a convention or silence a lint when a simpler idiomatic form exists.

## Fan out and verify

### Assign concern lenses

Give each [dimension and perspective](#review-each-dimension) one owner. For a partitioned target, Lenses 1 through 4 work within each slice.

1. **Correctness, Types & Security** covers correctness and error handling, types, invariants, and API surface, security and secrets, removed behavior, and dependencies, CI, release, and deployment.
2. **Simplicity, Design & Altitude** covers simplicity, DRY, idioms and existing primitives, altitude, and mechanical rule compliance.
3. **Conventions, Layout, Ordering & Comments** covers conventions, cross-file consistency, ordering and grouping, and comments and prose.
4. **Tests & Documentation** covers tests and documentation accuracy and scope. Lens 3 owns the writing and layout of documentation.
5. **Global / Cross-Boundary** checks DRY and consistency across slices, consumers in other slices and outside the diff, the history of every touched line, and overall architectural coherence.

### Schedule the review

Size each target separately. Use the large tier for whole repositories and changes spanning many files even when the line count is low.

- **Small** (up to about 3 small files or 150 changed lines). Run two lenses in parallel. **A. Correctness, Design & Tests** takes Lenses 1 and 2 and the tests from Lens 4. **B. Conventions, Layout, Ordering, Comments & Docs** takes Lens 3 and all documentation checks from Lens 4. Always keep the conventions review separate.
- **Standard** (about 150 to 1,500 changed lines). Run Lenses 1 through 4 in one parallel wave.
- **Large** (more than about 1,500 changed lines). Split files by locality, keeping tests with their implementation. Schedule Lenses 1 through 4 for each slice in bounded waves. Once all slices finish, run Lens 5 on the full target with the evidence from the slice reports.

For small and standard targets, Lens 1 takes the consumer and history checks and Lens 2 checks overall architecture. When CLI help, error messages, documentation, or other user-facing surfaces change, add a `usability-reviewer` where available to assess ease of use in the same wave.

Keep each wave within the available concurrency limit across all targets, including usability reviews. Aim for 4 to 6 concurrent reviewers on large targets. Queue excess assignments for the next wave. If delegation is unavailable, run each assignment yourself in a separate sequential pass and disclose the lack of independent review in the report.

### Brief reviewers

Use read-only `reviewer` agents or their equivalents. Give each reviewer only its target or slice, revision or diff range, verification command results, and exact lens name. Include the slice reports as part of the Lens 5 target, stripping proposed fixes and verdicts. Withhold the author's implementation brief, checklist, and rule interpretations. For an explicit design or plan conformance check, supply the design document separately. The coordinator runs coverage, builds, and other commands that require shell access.

Each reviewer loads this skill, reviews only its assigned lens without further delegation, and returns one text [report](#report). It edits no files and runs no mutating commands.

### Merge and verify findings

The coordinator merges reports across lenses and slices, maps usability categories to [severity levels](#classify-findings), and deduplicates findings. Resolve conflicting recommendations against the evidence. For example, preserve a necessary guard when a style suggestion would remove it.

In Fix mode, and in a re-review the user asks for, cover the whole changed construct and its surroundings again.

The coordinator verifies each candidate finding and its quoted evidence before presenting one unified report per target:

- Reproduce its trigger or trace it to quoted lines, check guards and callers that could invalidate it, and confirm platform behavior from documentation or source.
- Mark it **confirmed** if you demonstrate the trigger, or **plausible** if it depends on a realistic state you cannot fully construct. Drop it if the code provably prevents the trigger.
- Name any other code an impact claim relies on, and quote both the rule and the violating line for a convention finding.

Once findings are verified, make a fresh pass for defects the list missed: moved code that lost a guard, a flipped default, or setup without matching teardown.

These are not findings:

- Issues reported by the project's formatter, linter, or type checker.
- The contents of generated, vendored, lock, and minified files beyond implications of their diff like a dependency downgrade.
- Patterns whose documented rationale in code, commits, or the PR discussion still applies. A stated reason does not exempt a workaround whose root cause can be fixed.
- Findings that an open issue or PR / MR already tracks.
- Security issues with no reachable untrusted input.
- Personal preferences without a documented convention or established pattern behind them.

If the repository ignores the plans directory `.agents/plans/`, the coordinator saves the review briefs and verified findings there so they survive context compaction.

## Classify findings

Each finding needs a `file:line` reference, the triggering condition, the resulting failure or maintenance cost, a suggested fix, and its verification mark. Use the repository's severity scheme if it has one. Otherwise, use:

- **Critical**: Bugs that break core behavior, builds, or deployment, as well as security vulnerabilities and data loss.
- **Warning**: Edge-case failures with a named trigger, missing error handling, and maintainability problems with a concrete cost, including violations of documented convention, layout, and comment rules and missed simpler idioms.
- **Suggestion**: Improvements with no concrete failure or maintenance cost.

## Choose the mode

- **Review (default)**: Report findings without editing files, committing, or posting comments. Post PR / MR comments only when asked.
- **Fix**: Resolve every verified finding in the same round, including Suggestions and pre-existing issues around a diff, without deferring any to follow-up PRs or TODOs. Fix findings specific to a PR on its branch, and put pre-existing issues and repository-review fixes in scoped PRs / MRs. Resolve design questions from first principles and record each decision with its rationale in the PR / MR description. Rerun checks and re-review until no findings remain, then commit and publish through `git-workflow`.
- **Merge**: Once no findings remain, merge each reviewed PR / MR through `git-workflow`, which hands the merge to the `operator` agent when one is available, quoting the user's review-and-merge request verbatim as the approval. Then update pins or submodules that track the merged commit, and clean up as the `git-workflow` skill's Cleanup section describes.

## Report

For the top-level review, use the client's findings-report tool when available (`ReportFindings` in Claude Code). Otherwise, start with the reviewed revision and scope, a merge-readiness verdict, and finding counts by severity. Then list findings by severity and impact, grouping pre-existing issues separately. When the report would otherwise be long, summarize Suggestions as a count with one-line bullets.

Write each finding as one short, matter-of-fact paragraph. State the triggering scenario first so the author can grasp the issue at a glance, and quote no more than three lines of code. Anchor any posted inline comment to the shortest diff range that shows the problem.

Close with the checks you ran and their results, including any coverage or build results the findings rely on, consequential assumptions, anything left unverified, and any area the review did not cover. If there are no findings, say so. In fix and merge modes, also report the fixes, final checks, PR / MR states, and any actions only the user can take.
