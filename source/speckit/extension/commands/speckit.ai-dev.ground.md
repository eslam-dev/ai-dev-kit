---
description: "Resolve the plan's affected surface and its applicable rules from the ai-dev index, once"
---

# Ground the plan in the project index and rules

```text
$ARGUMENTS
```

This is the one place a Spec Kit feature looks up the codebase and loads `.ai/rules/`. If `ai-dev` is not on PATH, say so in one line and continue.

1. **Surface.** Use the lookups `AGENTS.md` already describes: `ai-dev query find "<feature in a few words>"` first, then `feature` or `impact` only for what the feature actually touches. Do not open a file the index answers. If `find` is still a `WEAK MATCH` after one rephrase, the work is greenfield.
2. **Rules.** Run `ai-dev query rules <path>` for the paths of that surface (for greenfield work, the paths the plan will create). Read the files it lists, skipping any already read this session. Do not read whole rule folders: the lookup already returns exactly the files that apply.
3. **Write it once, in `plan.md`.** Add the section below. If the plan template has its own rules table (for example "Project Rules Check"), fill that table from step 2 and leave the "Applicable rules" line out. Under the template's "Project Structure", write "see Affected Surface" instead of drawing a directory tree.

Tasks and implementation take file paths and rule files from the plan. They do not look up or load them again.

```markdown
## Affected Surface (from the project index)

- **Files and symbols**: [exact paths and `Class::method` names, or "none (greenfield)"]
- **Database**: [tables, columns, migrations]
- **Routes and entry points**: [route, hook, command, or job]
- **Callers and tests affected**: [from `ai-dev query impact`]
- **Applicable rules**: [files listed by `ai-dev query rules <path>`]
```
