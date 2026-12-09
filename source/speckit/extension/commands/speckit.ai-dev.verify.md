---
description: "Run the ai-dev completion gate once"
---

# Completion gate

```text
$ARGUMENTS
```

Run `ai-dev verify --gates` once. It covers the index checks, the project's own test, analyse, and lint scripts, and the spec itself (open tasks, unresolved `[NEEDS CLARIFICATION]` markers), so run none of those separately.

Fix every `BLOCKING` finding and failed gate in the code and rerun until it exits 0. Report its last line verbatim. This is the same gate `AGENTS.md` requires before reporting a change complete: do not run it a second time afterwards.
