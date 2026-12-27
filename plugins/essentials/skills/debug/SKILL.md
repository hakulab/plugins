---
name: debug
description: >-
  Run a hypothesis-driven debugging workflow that reproduces failures, falsifies ranked causes with
  read-only evidence, fixes the root cause, and verifies a failing-then-passing regression check.
  Use when diagnosing bugs, test failures, unexpected behavior, or environment regressions.
activation: on-demand
user-invocable: true
---

# Debug

Diagnose software defects from first principles by reproducing the failure, testing ranked hypotheses against read-only evidence, fixing the root cause at the layer that owns the broken invariant, and verifying the fix.

## Reproduce and bound

Capture the exact failing command, inputs, error output, and relevant environment details first. Establish a minimal, reliable reproduction before proposing causes so every observation maps cleanly to a concrete failure mode.

When local reproduction is impossible or execution tools are unavailable, state what is missing and narrow the failure using available logs, traces, stack frames, and code inspection.

## Defer environment and harness regressions

Check early whether the failure comes from a coding-agent harness, dotfiles, MCP servers, or host tooling setup. When that is the case, defer the repair to `harness-repair` if that skill is installed. Otherwise isolate and report the environment cause before modifying host configuration.

## Form ranked hypotheses

Propose 2 to 5 concrete, falsifiable hypotheses ranked by likelihood before editing any code. Name the suspected code path, state transition, or mechanism for each hypothesis, along with the observation that would confirm or rule it out.

## Falsify with read-only evidence

Test hypotheses in ranked order through read-only inspection across source files, logs, configuration, targeted read-only probes, and Git history when available. Cite concrete `file:line` evidence that confirms or eliminates each hypothesis.

Never apply speculative patches while the root cause remains unconfirmed. When evidence rules out the top hypotheses, update the ranked list from what you learned and keep narrowing until one mechanism explains the observed failure.

## Fix at the right altitude

Implement the minimal root-cause fix at the layer that owns the broken invariant. Update affected callers, schemas, or contracts only as needed for a coherent fix.

Avoid symptom patches, arbitrary retries, silenced errors, or weakened tests that mask the underlying defect.

## Verify failing-then-passing

Confirm that a targeted reproduction or regression check fails before the fix and passes once the fix is applied. Run relevant surrounding tests, type checks, or linters to catch regressions.

When execution tools are absent or a check cannot be run locally, report which verification steps were skipped and why. Summarize the confirmed root cause with `file:line` references, the fix applied, and every check run with its outcome.
