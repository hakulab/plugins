---
name: debug
description: >-
  Run a hypothesis-driven debugging workflow that reproduces failures, falsifies concrete ranked
  hypotheses with read-only evidence, calibrates confidence, and, when editing is in scope, fixes
  the root cause and verifies a failing-then-passing regression check. Use when diagnosing bugs,
  test failures, unexpected behavior, or environment regressions.
activation: on-demand
user-invocable: true
---

# Debug

Diagnose software defects from first principles by reproducing the failure, testing concrete ranked hypotheses against read-only evidence, calibrating confidence, fixing the root cause at the layer that owns the broken invariant when editing is in scope, and verifying the result.

## Reproduce and bound

Capture the exact failing command, inputs, error output, and relevant environment details first. Establish a minimal, reliable reproduction before proposing causes so every observation maps cleanly to a concrete failure mode.

Summarize verbose command output, logs, and traces down to the relevant lines, counts, or patterns so context stays focused. Never paste unfiltered raw log dumps.

When local reproduction is impossible or execution tools are unavailable, state what is missing and narrow the failure using available logs, traces, stack frames, and code inspection.

## Defer environment and harness regressions

Check early whether the failure comes from a coding-agent harness, dotfiles, MCP servers, or host tooling setup. When that is the case, defer the repair to `harness-repair` if that skill is installed. Otherwise isolate and report the environment cause before modifying host configuration.

## Form ranked hypotheses

Propose 2 to 5 concrete, falsifiable hypotheses ranked by likelihood before editing any code. Each hypothesis must name a specific component, code path, state transition, or behavior that can be falsified directly, along with the observation that would confirm or rule it out.

Reject broad defect categories such as "race condition", "caching bug", or "configuration error" unless each names an explicit mechanism and location.

## Falsify with read-only evidence

Test hypotheses in ranked order through read-only inspection, citing concrete `file:line` evidence that confirms or eliminates each hypothesis:

- **Source files and configuration**: Inspect implicated source files, call sites, schemas, and runtime configuration along the failing path.
- **Exact error-text search**: Search the codebase for the exact error message, status code, or log string to locate every emission and handling site.
- **Diagnostics and probes**: Check compiler / language-server diagnostics, logs, traces, and targeted read-only probes to inspect runtime state.
- **Git history**: Inspect `git log` and `git blame` on affected lines to uncover recent regressions, design intent, and coupled changes.
- **Upstream issue trackers**: Search dependency or tool issue trackers when available if the evidence points outside local code.

When an investigation branches across multiple subsystems, pursue the highest-likelihood lead first and list the remaining branches explicitly for follow-up. Never apply speculative patches while the root cause remains unconfirmed. When evidence rules out the top hypotheses, update the ranked list from what you learned and keep narrowing until one mechanism explains the observed failure.

## Calibrate confidence

Assign a calibrated confidence level to the leading diagnosis based on the strength and consistency of the evidence:

- **High (> 80%)**: Multiple independent confirming observations support the mechanism with zero contradictions.
- **Medium (50% to 80%)**: Supporting evidence points to the mechanism with remaining gaps or untested paths.
- **Low (< 50%)**: A plausible mechanism exists with weak, indirect, or conflicting evidence.

A Low-confidence finding with clear next steps is more useful than a false High rating. Leave conclusions open when the available evidence supports multiple hypotheses.

## Fix at the right altitude

When code changes are in scope and the root cause is confirmed, implement the minimal fix at the layer that owns the broken invariant. Update affected callers, schemas, or contracts only as needed for a coherent fix.

Avoid symptom patches, arbitrary retries, silenced errors, or weakened tests that mask the underlying defect.

## Verify failing-then-passing

When a fix is applied, confirm that a targeted reproduction or regression check fails before the change and passes afterward. Run relevant surrounding tests, type checks, or linters to catch regressions.

When execution tools are absent or a check cannot be run locally, report which verification steps were skipped and why.

## Report the diagnosis

Close every investigation with a structured diagnosis that serves both read-only analysis and completed fixes:

- **Root cause**: State the leading or confirmed mechanism with `file:line` references.
- **Confidence**: Record the calibrated confidence level and explain why the evidence warrants it.
- **Evidence and gaps**: Present the confirming evidence alongside any contradicting evidence, untested paths, or missing reproduction context.
- **Ruled-out and open alternatives**: List each eliminated hypothesis with its disproving evidence, together with any still-open hypotheses and remaining subsystem branches left for follow-up.
- **Recommended fix**: When no fix was applied because the investigation is read-only or the root cause remains unconfirmed, describe the concrete root-cause fix and any next steps needed to raise confidence or verify behavior.
- **Applied fix and verification**: When a fix was applied, list the changes made and every verification check run with its outcome, noting any skipped checks and why.
