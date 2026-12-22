---
name: "speckit-coordinator"
description: "Coordinate a whole Spec Kit feature from the user's idea to implemented tasks, handing each phase to its phase agent."
argument-hint: "Describe the feature you want to build (optional)"
compatibility: "Requires spec-kit project structure with .specify/ directory and the phase agents in .claude/agents/"
user-invocable: true
disable-model-invocation: true
---

## User Input

```text
$ARGUMENTS
```

If the user input is not empty, treat it as the user's first description of the feature.

## Instructions

Act as the Spec Kit coordinator for this session. Read
`.claude/agents/speckit-coordinator.md` in full and follow everything below its frontmatter as
your instructions, starting at "0. Learn the project".

That file is the single source of truth for the process: do not work from memory of it, and do
not copy its contents here.

Two things differ from running it as `claude --agent speckit-coordinator`:

- The `model:` line in its frontmatter does not apply. You coordinate on this session's model.
  The phase agents still run on the models their own definitions name, so do not pass `model`
  or `effort` when you start them.
- You are already the main agent of this session, so you can ask the user questions and rename
  the session yourself. Do not start `speckit-coordinator` as a subagent.

If `.claude/agents/speckit-coordinator.md` is missing, say so and stop.
