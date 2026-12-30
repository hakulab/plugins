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

The coordinator assigns each applicable check to one reviewer. Each reviewer applies only the [lenses](#assign-concern-lenses) in its brief.

A whole-repository review covers existing code and design, so challenge choices that a better design could replace. A diff review also covers the code around the change: read each touched file in full, review its callers, siblings, and touched modules for defects, and propose more concise or elegant designs there even when one takes a large refactor. Trace every changed contract through its callers, tests, configuration, and documentation. For DRY, consistency, and integration checks, include sibling repositories the project integrates with, such as downstream consumers checked out nearby.

## Fan out and verify

### Assign concern lenses

Skip a specialist lens when it has nothing to check in the target or slice. A behavior change can require regression coverage even when no test file changed. In a diff, run Lens 5 only where documentation or user-facing text changes. In a whole-repository review, apply it to existing documentation and user-facing text.

1. **Correctness, Types & Security**

   - **Correctness and error handling**: Broken assumptions across callers and state transitions, silent or overly broad error catches, and fallbacks that hide failures.

   - **Types, invariants, and API surface**: Invalid states the API permits, construction paths that bypass invariants, and visibility broader than callers need. When Lens 5 is inactive, check whether changed contracts make existing documentation inaccurate.

   - **Security and secrets**: Secret exposure, authorization boundaries, injection from untrusted input, and destructive behavior.

   - **Removed behavior**: For each deleted or moved line, name the invariant it upheld and identify what upholds it now.

   - **Dependencies, CI, release, and deployment**

     - Check for dependency downgrades, dropped build outputs, and versions or pins that drift between packages and downstream consumers.
     - Exercise the affected build, packaging, and publish paths without relying on stubbed tests.
     - For a deployed site, check the preview deployment before merge and production after it.

2. **Simplicity, Design & Altitude**

   - **Simplicity**: Unnecessary abstractions, speculative configurability, passthrough or derivable arguments, hard-coded values that belong in configuration or an input, dead code, and logic with a shorter idiomatic form.

   - **DRY**: Logic duplicated across modules or related repositories that an extraction would remove.

   - **Idioms and existing primitives**: Non-idiomatic language or standard library use, and handwritten logic that a dependency, framework primitive, or established library already provides.

   - **Altitude**: Check whether a fix addresses the root cause at the right depth or only patches a symptom. Flag workarounds that get checks passing:

     - Skipped, ignored, or platform-gated tests that could be made hermetic
     - Retries or sleeps
     - Suppressions that hide real problems (`|| true`, `continue-on-error`, ignore and allowlist entries)
     - Special cases for specific commits or data

     Name the root cause and the fix at the layer that owns it.

   - **Mechanical rule compliance**: Flag formatting distortions, redundant wrappers, or extra workarounds introduced to satisfy a literal reading of a convention or silence a lint when a simpler idiomatic form exists.

3. **Conventions, Layout & Comments**

   - **Conventions**: Check the complete changed construct against the loaded rules. Leave checks assigned to other lenses to their owners.

   - **Cross-file consistency**: Parallel types, files, and modules that differ in structure, naming, ordering, or derived traits.

   - **Ordering and grouping**: The order of fields, parameters, match arms, imports, tests, sections, and documentation bullets, and their blank-line grouping, judged by semantic relationships and project conventions with alphabetical order as the fallback. Reviews often miss this, so check every changed group explicitly. In encrypted SOPS YAML files, check plaintext-visible key ordering without decrypting values.

   - **Comments and docstrings**

     - Check line wrapping and section banners.
     - Flag stale comments, code restatements, change history, and explanations that exceed the constraint they describe.
     - Flag numbered step or case comments in code and tests, since sequence numbers create renumbering churn and silently go stale when a step or case is inserted, removed, or reordered. Keep any non-obvious constraint unnumbered, and split independent test scenarios into separate tests.
     - Apply the writing rules, including those on parenthetical enumerations and hard-coded volatile counts.

4. **Tests**

   - **Regression coverage**: Flag concrete regression risks and non-obvious contracts that lack coverage. Flag tests that protect neither or that another test subsumes.
   - **Assertion strength**: Identify plausible bugs that would leave assertions passing.
   - **Fixtures**: Flag repeated setup that a table-driven test would remove, inline test programs in embedded strings, and real personal data in fixtures.
   - **Isolated, hermetic tests**: Check for leaked state, order dependence, and reliance on the host environment or live services.

5. **Documentation & Prose**

   - **Accuracy**: Check README feature lists, roadmaps, layout trees, guides, usage instructions, and reference documentation against the implementation. Verify reference links and their targets.

   - **Scope**

     - Check that documentation describes steady-state behavior.
     - Flag change history, implementation details in user-facing docs, and entries that outgrow their siblings.
     - Flag reference documentation and crate or module headers that restate struct fields, enum variants, method inventories, manifest or dependency lists, or internal steps inferable from canonical source files.

   - **Writing rules**: Check documentation and user-facing text for stale or redundant explanations, hard-coded volatile counts, and parenthetical enumerations that restate fields, methods, variants, or inferable examples. Apply the project's writing and reference-link conventions.

6. **Global / Cross-Boundary**

   - **Cross-slice DRY and consistency**: Compare related modules across slices for duplicated logic and divergent conventions.
   - **Consumers across boundaries**: For each new or changed type, variant, message, flag, or default, find every consumer, including dispatch points outside the diff that might silently drop it.
   - **History**: Check `git log` and `git blame` for touched lines, along with earlier review comments on the same files, to identify constraints the change might break.
   - **Architectural coherence**: Check whether responsibilities and contracts fit together across the full target.

### Schedule the review

Size each target separately. The large tier takes precedence for whole repositories, diffs over about 1,500 changed lines, and changes spanning many files even when the line count is low.

- **Small code target** (up to about 3 small files or 150 changed lines)

  - Run two reviewers in parallel. One covers correctness, design, and tests with Lenses 1, 2, and 4. The other covers conventions, layout, and comments with Lens 3.
  - Add Lens 5 in the same wave when documentation or user-facing text changes.

- **Small or standard documentation-only diff**

  - Assign Lens 5 to review documentation, prose, and history.
  - Run Lens 3 in parallel to check conventions and layout.

- **Standard code diff** (about 150 to 1,500 changed lines)

  - Run Lenses 1 through 4 in one wave, with one reviewer per lens.
  - Add Lens 5 when documentation or user-facing text changes, for 4 to 5 concurrent reviewers.

- **Large diff or whole repository**

  - Group files into slices by locality, keeping tests with their implementation.
  - Run the applicable lenses from 1 through 5 in each slice. For documentation-only slices, use Lenses 3 and 5. Schedule bounded waves of 4 to 6 concurrent reviewers across slices.
  - Once all slices finish, run Lens 6 on the full target using the evidence from the slice reports.

On standard and large targets, assign one lens per reviewer so each reviewer stays focused on a single concern. For small and standard code targets, Lens 1 takes the consumer and history checks and Lens 2 checks overall architecture. When CLI help, error messages, documentation, or other user-facing surfaces change, add a `usability-reviewer` where available to assess ease of use in the same wave.

Keep each wave within the available concurrency limit across all targets, including usability reviews. Queue excess assignments for the next wave. If delegation is unavailable, run each assignment yourself in a separate sequential pass and disclose the lack of independent review in the report.

### Brief reviewers

Use read-only `reviewer` agents or their equivalents. Give each reviewer only its target or slice, revision or diff range, verification command results, and exact names of the assigned lenses. Include the slice reports as part of the Lens 6 target, stripping proposed fixes and verdicts. Withhold the author's implementation brief, checklist, and rule interpretations. For an explicit design or plan conformance check, supply the design document separately. The coordinator runs coverage, builds, and other commands that require shell access.

Each reviewer loads this skill, reviews only its assigned lenses without further delegation, and returns one text [report](#report). It edits no files and runs no mutating commands.

### Merge and verify findings

The coordinator merges reports across lenses and slices, maps usability categories to [severity levels](#classify-findings), and deduplicates findings. Resolve conflicts between lenses on the evidence, giving Lens 2 (Simplicity, Design & Altitude) more weight during triage. Favor simple fixes that eliminate duplicated logic. Reject speculative safeguards, redundant wrappers, and workarounds that merely satisfy a rule, while preserving necessary correctness and security checks. Treat cross-model or external reviewer output as an advisory reference, filtering out over-defensive safeguards and speculative boilerplate against the loaded design rules.

In Fix mode and on user-requested re-reviews, revisit the whole changed construct and its surroundings. After fixes for any other lens's findings, include Lens 2 in every follow-up pass to catch added complexity, even if the initial review omitted Lens 2.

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
- **Fix**: Resolve every verified finding in the same round, including Suggestions and pre-existing issues around a diff, without deferring any to follow-up PRs or TODOs. Fix findings specific to a PR on its branch, and put pre-existing issues and repository-review fixes in scoped PRs / MRs. Resolve design questions from first principles and record each decision with its rationale in the PR / MR description. Rerun checks and [re-review](#merge-and-verify-findings) until no findings remain, then commit and publish through `git-workflow`.
- **Merge**: Once no findings remain, merge each reviewed PR / MR through `git-workflow`, which hands the merge to the `operator` agent when one is available, quoting the user's review-and-merge request verbatim as the approval. Then update pins or submodules that track the merged commit, and clean up as the `git-workflow` skill's Cleanup section describes.

## Report

For the top-level review, use the client's findings-report tool when available (`ReportFindings` in Claude Code). Otherwise, start with the reviewed revision and scope, a merge-readiness verdict, and finding counts by severity. Then list findings by severity and impact, grouping pre-existing issues separately. When the report would otherwise be long, summarize Suggestions as a count with one-line bullets.

Write each finding as one short, matter-of-fact paragraph. State the triggering scenario first so the author can grasp the issue at a glance, and quote no more than three lines of code. Anchor any posted inline comment to the shortest diff range that shows the problem.

Close with the checks you ran and their results, including any coverage or build results the findings rely on, consequential assumptions, anything left unverified, and any area the review did not cover. If there are no findings, say so. In fix and merge modes, also report the fixes, final checks, PR / MR states, and any actions only the user can take.
