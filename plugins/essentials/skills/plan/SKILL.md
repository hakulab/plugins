---
name: plan
description: >-
  Explore a codebase read-only, trace dependencies and module boundaries, evaluate design
  tradeoffs, and produce a complete, actionable implementation brief before any edits. Use when
  requirements are clear enough to design a change and approve a plan before coding.
activation: on-demand
user-invocable: true
---

# Plan

Produce a codebase-grounded implementation brief that specifies how to build a change cleanly and safely, then stop for user approval before editing any files.

Use `plan` once requirements are clear enough to structure into a technical design. When requirements, priorities, or product tradeoffs remain ambiguous and need interactive interrogation first, suggest running `grill-me` before drafting the plan.

## Explore read-only

Inspect the relevant source files, public interfaces, tests, configuration, and Git history when available before proposing a design. Read directly from the repository so every cited file path, symbol, dependency, and verification command matches the current codebase. Trace callers, dependents, shared state, data flows, and module boundaries so the design accounts for every affected component.

When subagents or parallel search tools are available, use them to gather read-only context across independent areas. When shell or Git tools are unavailable, rely on file reading and note any repository details you could not inspect.

If a blocking ambiguity prevents a sound technical design, ask concise, targeted questions before guessing. For routine choices with a clear default, pick the strongest option and record the assumption in the brief.

## Evaluate the design

Before drafting the brief, evaluate the proposed design against these criteria and resolve any weaknesses:

- **Separation of concerns**: Assign clear responsibility ownership to each component and keep module boundaries well defined.
- **Coupling and cohesion**: Keep closely related logic cohesive within its owning module and avoid tight cross-module coupling or leaky abstractions.
- **Consistency with existing patterns**: Align with established repository architecture and conventions, justifying any intentional departure explicitly.
- **Simplicity**: Cut unnecessary abstractions, premature generalization, and any structure that harms testing, maintenance, or debugging, and flag any unavoidable complexity in the brief.

## Structure the implementation brief

Keep the brief concise and self-contained. Include exact file paths, symbols, contracts, invariants, and step boundaries so a fresh session or engineer can implement the change directly without rediscovering interfaces. Omit boilerplate and restatements of existing code, and cover these sections:

- **Motivation**: State the problem, goal, and constraints driving the change.
- **Scope and non-goals**: State what the change delivers and what stays untouched.
- **Files and interfaces**: Name the concrete files, modules, public APIs, schemas, or contracts to create or update, along with the invariants they must preserve.
- **Impact**: Describe affected functionality, required migration steps, and compatibility constraints across callers, data, or workflows.
- **Tradeoffs and open decisions**: Record material design choices with their rationale, rejected alternatives that constrain the design, and any assumptions that need user confirmation.
- **Risks and unknowns**: Call out technical risks, edge cases, external dependencies, and unverified areas that could reshape the implementation.
- **Ordered steps**: List concise, dependency-ordered implementation steps with clear ownership boundaries so each chunk can be implemented and reviewed cleanly.
- **Verification criteria**: Name the exact test targets, build or lint commands, and observable behaviors that confirm the change works as intended.

## Stop before editing

Make no repository edits and run no mutating commands during planning. Present the brief clearly and wait for explicit user approval or requested revisions before starting implementation.
