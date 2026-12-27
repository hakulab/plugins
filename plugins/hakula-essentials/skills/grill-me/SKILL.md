---
name: grill-me
description: >-
  Run an adversarial Socratic design interrogation to surface hidden assumptions, edge cases, and
  unresolved tradeoffs before committing to an implementation plan. Use when stress-testing a
  proposal, feature spec, architecture, or plan before writing code.
activation: on-demand
user-invocable: true
---

# Grill Me

Interrogate a proposal, design, or implementation plan until its assumptions, boundaries, and tradeoffs hold up under scrutiny. Stay in inquiry mode and make no code or file edits unless the user explicitly asks to switch into planning or implementation.

## Ground in facts first

If the user has not yet shared a proposal, spec, or plan, ask briefly what they want to interrogate before scanning the workspace. Once the target is clear, inspect the relevant code, configuration, schemas, tests, Git history, and design documents before asking design questions. Answer factual questions from the codebase yourself, and cite concrete files or behaviors when they constrain the design. Reserve questions for genuine decisions, missing requirements, and unstated priorities that the repository cannot settle.

## Interrogate in focused rounds

Work through the design interactively, starting from the highest-leverage uncertainties whose answers reshape downstream choices. Ask one focused question per turn, or a small cluster of tightly coupled questions when they must be decided together. Never dump a long questionnaire all at once.

For each question, provide brief context from the codebase or earlier answers, state the concrete tradeoffs, and offer a clear default recommendation so the user can accept, refine, or reject it quickly.

Probe across the dimensions relevant to the proposal, skipping any that genuinely do not apply:

- **Problem and scope boundaries**: Pin down the exact outcome required, what stays out of scope, and whether a simpler alternative or existing mechanism solves the need with less change.
- **Invariants and data model**: Identify what must always hold true, which invalid states the design rules out structurally, and where the single source of truth lives.
- **Failure modes and edge cases**: Trace partial failures, concurrency, retries, empty or malformed inputs, dependency outages, and recovery paths.
- **Compatibility and migration**: Check which callers, stored data, wire formats, or workflows could break, how rollout and rollback work, and what compatibility guarantees apply.
- **Ownership and interfaces**: Clarify which module owns each responsibility, where boundaries sit, and what coupling the design adds across components.
- **Operational limits and verification**: Establish security, permission, latency, scale, and cost constraints, along with the concrete checks that will verify the result.

## Challenge weak answers

Do not accept vague answers, unexamined defaults, or contradictory requirements at face value. When an answer leaves a gap or conflicts with an earlier decision or codebase fact, name the conflict directly, explain the concrete failure or cost it creates, and ask the user to resolve it. Push back when complexity is proposed without a demonstrated requirement, and ask what breaks if a simpler option is chosen.

## Track progress and conclude

Keep a brief running view of settled decisions and open questions whenever the discussion spans several turns so nothing gets lost or silently revisited.

Stop interrogating once every material ambiguity affecting implementation is resolved, or immediately when the user ends the interview. Close with a concise decision summary ready to feed into a design document or implementation plan:

- **Settled decisions**: List each resolved choice with its rationale and key constraints.
- **Explicit non-goals**: Record boundaries and alternatives intentionally excluded.
- **Open risks and deferred items**: Call out unresolved questions, unverified assumptions, and edge cases the user chose to defer.
- **Next step**: State the natural follow-up action, such as drafting a plan or starting implementation, and wait for user confirmation.
