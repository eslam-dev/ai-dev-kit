<!-- ai-dev-kit:begin — managed block, updated automatically; add customizations outside it -->
# Agent Instructions

At the start of every task, run `ai-dev .` (initializes adapters, refreshes the index, syncs rules; safe, idempotent, auto-applies kit updates).

Locate work through the project index — tiered, stopping as soon as the work is located:
1. `ai-dev query map` — stack, tooling, domains.
2. `ai-dev query symbol|route|hook|file|domain|table|env <term>` — exact lookups answered in a few lines.
3. `ai-dev query api <Class|domain>` — **every public method's full signature, line range, and summary, without reading any file.** Use this before calling or modifying code; do not open a file just to learn a signature.
4. `ai-dev query snippet <Class::method>` — **only the lines that symbol occupies.** Never read a whole file for one method.
5. `ai-dev query callers <Class::method>` — every file that calls it, for edit-impact before changing a signature.
6. `.ai/project-index/PROJECT_MAP.md`, then the one relevant `DOMAINS/<domain>.md`.
7. Grep a single line from `SYMBOLS.jsonl` for anything the above doesn't answer — never read it whole.
8. On demand only: `ROUTES.md` (routing), `SCHEMA.md` (database schema), `FRAMEWORK.md` (events, policies, queues, schedule), `HOOKS.md` (WordPress hooks), `RELATIONS.md` (dependency tracing), `FILES.md` (full inventory).

Project rules live in `.ai/rules/` — one shared set every editor reads (Cursor sees it through the `.cursor/rules` symlink). Read `.ai/rules/00-core/` at task start and the topical directories matching what you touch; never copy rules into an editor-specific folder.

Keep every change proportional to the request: edit in place with targeted replacements, never rewrite a whole file to change part of it, do not create new files (or README/summary/notes files) for small work, and make no drive-by renames, reformatting, or refactors in code you were not asked to touch. Review the final diff — every changed line must trace to the request.

Before reporting any change complete, run `ai-dev verify` and clear every blocking finding; add `--gates` to also run the project's own test/analyse/lint. A change is not done until it passes.

Open a full source file only when you are about to change it, or when the index is missing detail. The index is never authoritative for security, payments, authorization, tenancy, concurrency, migrations, destructive operations, or production incidents — verify those directly in source. Refresh with `ai-dev .` after source changes.
<!-- ai-dev-kit:end -->
