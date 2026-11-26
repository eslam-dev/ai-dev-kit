---
name: build-project-index
description: Create or incrementally update the project-local code intelligence index before working on the repository.
---
# Build Project Index

## Automatic usage
The index refreshes itself: every `ai-dev query` re-parses changed files first (one stat walk when nothing changed). Run the full pipeline only on first setup or after a kit update:

```bash
ai-dev .
```

## Read order (tiered — stop as soon as the work is located)
1. The project card in `AGENTS.md` — stack, business features, entry points. `ai-dev query brief` for the full version.
2. `ai-dev query find "<task>"` — the files and line ranges the task touches.
3. `ai-dev query feature <Entity>` / `api <Class>` / `snippet <Class::method>` / `impact <Class::method>`.
4. On demand only: `PROJECT_MAP.md`, `ROUTES.md` (routing), `SCHEMA.md` (database), `FRAMEWORK.md` (events, policies, queues).
5. Real source files required by the current task.

## Full rebuild
Use only for corruption, index-format upgrades, or large structural reorganizations:

```bash
ai-dev-project-index . --full
```

## Completion
Nothing to do — the next `ai-dev query` or `ai-dev verify` picks up source changes. Run `ai-dev .` when models or routes changed, so the project card in `AGENTS.md` is regenerated.
