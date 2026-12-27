---
name: handoff
description: >-
  Distill an active session into a self-contained continuation brief grounded in live workspace
  state. Use when switching models or harnesses, approaching context limits, or handing work to a
  fresh session without carrying over the full transcript.
activation: on-demand
user-invocable: true
---

# Handoff

Distill the current session into a self-contained continuation brief that a fresh session, different model, or different coding-agent harness can pick up immediately with no prior transcript.

## Ground in live workspace state

When shell or Git tools are available, run read-only checks to capture the current repository root, branch name, `HEAD` commit SHA, dirty or staged files, untracked files, and any active PR / MR or issue references. Make no edits to the repository while preparing the handoff.

When shell or Git tools are unavailable, state explicitly that workspace metadata comes from conversation context and mark every unverified item clearly.

Never include secret values, access tokens, private keys, or credentials anywhere in the brief. Reference only secret file paths or variable names when the next session needs to know where configuration lives.

## Write a self-contained continuation brief

Present the brief so the user can paste it directly as the opening prompt of a new session. Include every concrete path, identifier, and constraint needed to continue, while cutting chronological chatter and abandoned drafts. Cover these sections:

- **Objective and scope**: State the original goal, what is already completed, and any active constraints or non-goals.
- **Workspace state**: Record the repository, branch, and `HEAD` commit SHA, along with dirty, staged, or untracked files and any linked PR / MR or issue references.
- **Verified facts and ruled-out dead ends**: Cite confirmed findings with `file:line` references, list commands already run with their outcomes, and document approaches tried and eliminated so the next session avoids repeating them.
- **Settled decisions and open questions**: Summarize confirmed choices with their rationale, alongside unresolved questions or assumptions still awaiting user input.
- **Next step and verification**: Specify the exact next concrete action to execute and the verification commands or acceptance criteria to run afterward.

## Keep the brief ready to paste

Keep each section easy to scan and proportional to the remaining work. Omit empty sections, flag any unverified claims explicitly, and avoid references to earlier conversation turns that the next session cannot see.
