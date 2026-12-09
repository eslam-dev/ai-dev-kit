<!-- ai-dev-kit:begin — managed block, updated automatically; add customizations outside it -->
# Agent Instructions

The **Project card** below this block is the project's map — stack, business features, entry points. Do not explore to rediscover it. The index refreshes itself on every `ai-dev query`; run `ai-dev .` only on first setup or after a kit update.

Locate work with `ai-dev query` — stop as soon as the work is located:
1. `find "<task in a few words>"` — **start here.** The files and exact line ranges the task touches, with the route → handler → service chain and tests. Read only those ranges. `context "<task>"` also inlines the top method bodies under one token budget. A `WEAK MATCH` header means the wording missed: rephrase with words from the card instead of trusting the list.
2. `feature <Entity>` — every file of one business entity (model, controller, service, admin, migrations, tests) with its routes, table columns, and relations. `brief` — the full project overview.
3. `api <Class>` — every public method's signature, line range, and summary without opening the file. `snippet <Class::method>` — only that symbol's lines. Never read a whole file for one method or one signature.
4. `impact <Class::method>` — callers (method + line), routes, tests. Run it before changing a signature or behavior.
5. Exact lookups: `symbol|route|hook|file|table|env|domain <term>`. The generated maps in `.ai/project-index/` (`PROJECT_MAP.md`, `ROUTES.md`, `SCHEMA.md`, `FRAMEWORK.md`, `HOOKS.md`) are on-demand only; never read `SYMBOLS.jsonl` whole.

Project rules live in `.ai/rules/` — one shared set every editor reads (Cursor sees it through the `.cursor/rules` symlink). Run `ai-dev query rules <path>` for the files that apply to what you are editing and read only those — the always-on ones once per session; never copy rules into an editor-specific folder.

Keep every change proportional to the request: edit in place with targeted replacements, never rewrite a whole file to change part of it, do not create new files (or README/summary/notes files) for small work, and make no drive-by renames, reformatting, or refactors in code you were not asked to touch. Review the final diff — every changed line must trace to the request.

Before reporting any change complete, run `ai-dev verify` and clear every blocking finding; add `--gates` to also run the project's own test/analyse/lint. A change is not done until it passes.

Open a full source file only when you are about to change it, or when the index is missing detail. The index is never authoritative for security, payments, authorization, tenancy, concurrency, migrations, destructive operations, or production incidents — verify those directly in source.
<!-- ai-dev-kit:end -->

<!-- ai-dev-card:begin — generated from the project index by `ai-dev .`; do not edit -->
## Project card

```text
ai-dev-kit: Generic
areas: source, tools
entry: wp action · wp activation · wp deactivation
```

More: `ai-dev query brief` (full), `ai-dev query feature <Name>` (one entity's files).
<!-- ai-dev-card:end -->
