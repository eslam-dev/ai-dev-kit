# Changelog

## 1.10.0

**GitHub Spec Kit, joined to the index.** Spec Kit owns the workflow; the kit supplies the facts
about the codebase and the completion gate. Until now the only link was a
`.specify/memory/project-index.md` note that no Spec Kit command reads.

- **`ai-dev` Spec Kit extension** (`source/speckit/extension`). Two hooks on the core commands,
  each replacing repeated work rather than adding a step. `speckit.ai-dev.ground` before plan is the
  one lookup of a feature: the affected surface from `ai-dev query`, plus exactly the rule files
  `ai-dev query rules` returns for those paths, written once into the plan (its own rules table is
  filled when the template has one); tasks and implement reuse it. `speckit.ai-dev.verify` after
  implement is the single `ai-dev verify --gates` run. It replaces hand-written "load the rules
  before every step" hooks, which re-read whole rule folders up to eight times per feature.
- **A project's own hooks file is never rewritten silently.** When `.specify/extensions.yml` holds
  hooks the project wrote itself, `ai-dev .` prints one notice and leaves it alone (Spec Kit
  re-serialises the file on install, dropping comments); `ai-dev spec sync` installs on demand.
- **`ai-dev spec init [--integration NAME]`** runs `specify init` for the detected coding agent and
  installs the extension. **`ai-dev spec sync`** refreshes it; every `ai-dev .` does the same
  whenever `.specify/` exists, so adopting Spec Kit later needs no extra step. A missing `specify` CLI is one notice,
  never a failed pipeline.
- **`ai-dev spec status [--json]`** — every spec (`.ai/specs/` and Spec Kit's `specs/`) with tasks
  done/total and unresolved `[NEEDS CLARIFICATION]` markers.
- **`ai-dev verify` checks specs.** Blocking when tasks are checked while a marker is unresolved;
  a warning for open tasks in the active spec only (Spec Kit's current feature, else the newest
  spec-lite directory), so finished-but-untidy old specs add no noise.
- **`ai-dev spec <slug>`** in a Spec Kit project points at `/speckit-specify` instead of creating a
  second spec tree; `--lite` forces spec-lite. The command moved from the `ai-dev` dispatcher to a
  new `ai-dev-spec` executable (rerun `install.sh`).

The extension carries no template preset on purpose: Spec Kit resolves preset templates with
PyYAML from the system Python, so a preset would break `/speckit-plan` on machines without it.

## 1.9.0

**Understand the project first, then pay less for every answer.** Measured on a 163-file
Laravel + Filament app (`ai-dev bench`, tokens = bytes/4): orientation costs ~537 tokens (`brief`)
instead of ~4,300 for the generated maps; always-on rules drop from ~1,996 to ~1,393 tokens; the
expected file is in the top 3 for 100% of 40 generated tasks (ranked first for 75% — an upper bound,
since those tasks come from the index's own docblocks and names).

Understanding
- **Features.** Every file is assigned the business entity it belongs to, derived from the model
  classes — `Teacher` gathers its model, controller, service, Filament resource, migrations, tests.
  Directory layers (`Http`, `Models`) remain as `domain`, but they describe the framework.
- **`ai-dev query brief` (new)** — stack and versions, each feature with its layers, table,
  relations and routes, entry points, most-called classes, entity-less shared services.
- **Project card in `AGENTS.md`** — a ~300-token, count-free version of the brief, written below the
  managed block by `ai-dev .`. Always in context, so orientation costs no tool call.
  `CLAUDE.md` now imports `AGENTS.md` (`@AGENTS.md`) instead of telling the agent to go read it.
- **`ai-dev query feature <Entity>` (new)** — one entity's files, routes, table columns, relations.

Smarter lookups
- **`find` matches method bodies and prefixes.** The index stores the most frequent identifier words
  of each body; `refunding` matches `refund`.
- **`find` says when it does not know.** `WEAK MATCH` plus `not in the index: <words>` replaces a
  confident list of wrong files (previously `find "order payment refund"` on an app with no orders
  returned one unrelated method with no warning).
- **`find` follows the chain** — the best hit lists the project methods it calls, with ranges.
- **Call graph is per method and resolves receivers** through typed properties, promoted constructor
  params, and typed arguments. `$this->orders->refund()` was previously not recorded at all.
- **`ai-dev query impact <Class::method>` (new)** — callers (method + line), routes, tests.
  `callers` now returns methods with lines instead of files.
- **`ai-dev query rules <path>` (new)** — the `.ai/rules` files that apply to a path.

Fewer tokens
- **Grouped output.** `file`, `api`, and `find` print a path once and then `range  name(signature)`
  rows. `file` on a 480-line controller: 1,275 → 583 bytes.
- **`find` no longer collapses to names-only.** It keeps fewer, better rows (files near the top
  score; four symbols for the best file, two for the rest) and degrades full → no docs → names.
- **No manual refresh.** `ai-dev query`, `ai-dev verify`, and the MCP server re-index changed files
  before answering; an unchanged project costs one stat walk (~50 ms) and writes nothing.
  `--no-refresh` / `AI_DEV_NO_REFRESH=1` opt out. A query never creates an index where none exists.
- **`ai-dev .` prints one line** (`-v` for the full report); warnings and migration notices still show.
- **Always-on rules ≤1,400 tokens** (was ≤2,000): `10-minimal-change` rewritten at 70% of its size
  with every rule kept; `05-agent-model-router` is now attached on demand instead of always.
- **`FILES.md`, `RELATIONS.md`, `DOMAINS/*.md` are no longer generated** and are removed on the next
  run — `query file|feature|domain|impact` answer the same questions in a few lines.
  `PROJECT_MAP.md` is now the brief plus entry points and the legend.
- Laravel `public/` assets and `*.min.js` are no longer indexed; a Blade file directly in
  `resources/views/` no longer becomes its own domain; `Filament`/`filament` are one domain.

Measurement
- **`ai-dev bench` (new)** — always-on cost, `brief` vs maps, file read vs `snippet`/`api`, and
  `find` accuracy on generated tasks or your own (`--tasks`, lines of `task => path/fragment`).
- MCP: `project_brief`, `describe_feature`, `change_impact`, `rules_for` (16 tools total).

Upgrade notes
- Index format 1.6.0: the first run after upgrading rebuilds the index.
- Anything that read `FILES.md`, `RELATIONS.md`, or `DOMAINS/*.md` directly must switch to
  `ai-dev query`. Per-domain rule stubs now point at `ai-dev query domain <name>`.
- Record shape: file-level `calls` moved onto each function symbol; `--json` for `find` is now
  `{weak, missing, files}` and `callers` rows carry `line`/`caller`/`resolved`.
- Projects that had a root Blade file as a "domain" keep its (now unused) `65-domain/<name>/` stub.

## 1.8.0

**Read only what the task touches.** Every lookup so far needed the agent to already know a name —
a class, a route, a domain. To find that name it still walked `PROJECT_MAP.md` → a domain map →
source files. This release answers "where do I work?" directly from the task text.

- **`ai-dev query find "<task>"` (new): task → ranked files and exact symbol line ranges**, plus the
  matching routes and each file's tests. IDF-weighted over names, paths, docblock summaries, routes,
  and tables, so ubiquitous words carry little weight; multi-term coverage beats single-word hits;
  test files rank low unless the task is about tests. A type row is dropped when its methods
  already matched — no tokens spent on `class X` next to `X::refund`.
- **`ai-dev query context "<task>"` (new): `find` plus the source of the best-matching methods**,
  packed under one budget (default 1500 tokens). Inlines function bodies only — never a whole
  class — and lists what did not fit as ranges to read only if needed.
- **MCP: `locate` and `task_context`** expose the two as native tools (12 tools total).
- **`--budget TOKENS` now exists.** The per-answer ceiling was documented in code and in truncation
  hints ("raise --budget") but the flag was never wired up.
- **Every symbol row carries its end line** (`path:9-14`, not `path:9`) in `symbol` and `file`
  output, so a range read replaces a whole-file read.
- **`snippet` names same-named symbols** it did not pick (`also named refund: OrderTable::refund …`),
  so an ambiguous name costs one line instead of a wrong read and a re-read.
- **`table` output is budgeted** like every other answer.
- `AGENTS.md`, the Copilot adapter, and `00-core/project-navigation.mdc` now make `find` step one.
  The always-on budget still holds (≤2000 tokens).

## 1.7.0

**Enforcement.** The kit has always *told* agents not to write N+1 queries; nothing could tell
whether one was written. This release adds the two levels of enforcement that prose cannot provide:
a runtime guard that makes a lazy load throw, and a completion gate that has to pass.

- **`ai-dev verify` (new command): the completion gate.** Runs index-based checks with no PHP and no
  project execution — WordPress REST routes with no `permission_callback` (detected since 1.3 but
  only ever printed into `HOOKS.md`, now blocking), Eloquent models declaring neither `$fillable` nor
  `$guarded`, migrations with a missing or empty `down()`, and Laravel strict mode absent (warning,
  never blocking). `--gates` additionally runs the project's own `composer` test/analyse/lint
  scripts, resolved from `composer.json` and **skipped rather than failed** when a tool is absent.
  Exit codes: `0` clean, `1` blocking, `2` could not run.
  The default mode is static and fast, and names the gates still owed.
- **The gate is required, not suggested.** `00-core/00-operating-principles.mdc` and the `AGENTS.md`
  managed block now both state that a change is not done until `ai-dev verify` passes.
  `ai-dev verify --install-hook` additionally merges a blocking `Stop` hook into
  `.claude/settings.json` — opt-in only, never during `ai-dev .`, and it preserves existing settings.
  The hook translates verify's exit 1 into Claude Code's blocking exit 2, so a missing index can
  never trap an agent in a loop. **Honest limit: hooks cover Claude Code and Cursor only — the other
  14 editor adapters get the rule, which is advisory by construction.**
- **`harden-runtime` (new skill): Laravel's runtime guards, staged.** `Model::preventLazyLoading()`
  turns an N+1 into a failing test instead of a code-review opinion. Ships four assets as a ladder —
  `DB::prohibitDestructiveCommands()` first (near-zero false positives), then `preventLazyLoading` in
  tests only, then dev + `handleLazyLoadingViolationUsing()` so **production logs instead of
  throwing**, then the full `shouldBeStrict()` bundle — plus a `StrictModeTest.php` that proves the
  mode is actually on, since a call sitting behind a disabled flag is not enforcement. The kit never
  writes into `app/`; the agent applies the assets. Never auto-enabled on an existing project.
  Assets ship as Markdown with fenced snippets, not as `.php` files: the indexer parses `.php` as
  project source, so a stub would land in the index as phantom symbols, routes, and call edges — and
  these snippets are `boot()` fragments that could never run as standalone files anyway.
- **The evidence the rules always demanded.** `optimize-query` used to say "compare query count at
  small and larger cardinalities" with no mechanism, and `EXPLAIN` appeared nowhere in the kit. It now
  ships `assets/QueryCountTest.php` — count at 1 row vs 10 rows, assert equality — and names
  `EXPLAIN`/`EXPLAIN ANALYZE` for execution plans.
- **`laravel_version` in the detected stack**, so version-gated APIs are only ever suggested where
  they exist. No index-format bump: `stack` is recomputed every run and is not part of the cached
  per-file record, so no project pays a full re-parse.
- **Fixed: the always-on token budget was never actually enforced.** `doctor.sh` measured the
  template library only, which never included the two `alwaysApply: true` rules
  `ai-dev-project-rules` generates into every project. Real always-on cost was ~2,339 tokens against
  a 2,000 budget — over since 1.4.0, and invisible. `tools/measure-context.py` now counts them, and
  the overrun was paid down to ~1,996 by pure deduplication: `00-core/project-navigation.mdc` no
  longer restates the tiered ladder `AGENTS.md` carries in full, `rule-maintenance` is glob-scoped
  instead of always-on, and `10-minimal-change`/`00-operating-principles` lost text that duplicated
  each other. Every imperative was kept and is asserted in the smoke suite.

## 1.6.0

**One rule set, every editor.** Project rules moved out of the Cursor-specific folder into a single
shared location, and thirteen more editors now get an adapter.

- **Rules live in `.ai/rules/`.** One directory, read by every tool — no per-editor copies of the
  same rule. `.cursor/rules` becomes a **symlink** to `../.ai/rules` (Cursor is the one tool that
  auto-loads a directory of `.mdc` files, so it keeps working unchanged). Projects seeded by kit
  ≤1.5 are migrated automatically on the next `ai-dev .`: every file — kit-seeded, locally edited,
  and hand-written — moves into `.ai/rules/`, then the symlink replaces the old directory. The seed
  manifest moves with it (`.ai/rules/.seed-manifest.json`), so hash-tracked updates, pruning, and
  `kept: (locally modified)` behave exactly as before.
  `ai-dev` prints a warning when `.gitignore` excludes `.ai/` — ignore `.ai/project-index/` instead,
  or your rules stop being committed.
- **Editor adapters for 13 more tools:** Kilo Code (`.kilo/rules/`, plus the `instructions` glob in
  `kilo.jsonc`, and legacy `.kilocode/rules/`), Windsurf (`.windsurf/rules/`), Devin Desktop
  (`.devin/rules/`), Antigravity (`.agents/rules/`), Roo Code (`.roo/rules/`), Cline (`.clinerules`,
  directory or single file), Continue (`.continue/rules/`), Trae, Junie, Zed (`.rules`), Gemini CLI
  (`GEMINI.md`), and Aider (`CONVENTIONS.md`) — alongside the existing Claude Code, Copilot, and
  Specify adapters. Each is a short managed-block pointer to `AGENTS.md` and `.ai/rules/`, never a
  copy of the rules, so the always-on context cost stays flat no matter how many editors you enable.
  Windsurf/Devin and Continue adapters carry the always-on frontmatter their format expects, written
  above the managed block so your customizations still survive updates.
- **Adapters are seeded for editors the project actually uses**, detected from their own config
  directory. Add others explicitly with `ai-dev . --editors=kilo,windsurf` (or `--all-editors`); the
  choice is remembered in `.ai/editors` and re-applied on every run. `ai-dev editors` lists them all.
- `tools/measure-context.py` now measures `.ai/rules` and every adapter path; `doctor.sh` and the
  smoke suite cover the new layout, the migration, and the adapter lifecycle.

## 1.5.0

**The declaration layer** — agents now learn how to call project code, and where to edit it, without opening files. Index format `1.5.0` (rebuilds automatically).

- **Full signatures in the index.** Every PHP method/function record now carries `sig` (`(Order $order, ?int $cents = null, bool $notify = true): RefundResult`), `end` (closing line, so a symbol is an exact range not just a start), `doc` (first line of its PHPDoc), and `visibility`. Classes carry ranges and summaries too.
- **String/comment masking.** Structural scanning (body ranges, call edges, route/hook statements) now runs on a copy with string literals, `//`/`#`/`/* */` comments, and heredocs blanked out at identical offsets. A `}` inside a string or a `;` inside a comment can no longer corrupt a symbol range or truncate a route definition — most of the value of a real AST parser, without requiring PHP to be installed.
- **Call graph.** Per-file `calls` edges (`$this->m()`, `Class::m()`, `new Class()`, `$var->m()`), powering reverse lookup.
- **Three new `ai-dev query` subcommands:**
  - `api <Class|domain|path>` — the callable surface: every public method with signature, line range, and summary, no bodies.
  - `snippet <Class::method>` — only the lines that symbol occupies, with line numbers. On a 60-method class this is **~104 tokens instead of ~3,095 for the whole file (97% less)**.
  - `callers <Class::method>` — every indexed file that calls it, for edit-impact before changing a signature.
- **`ai-dev-mcp` (new command): an MCP stdio server** exposing the index as 10 native tools (`project_map`, `find_symbol`, `list_api`, `read_symbol`, `find_callers`, `find_route`, `find_hook`, `describe_file`, `describe_domain`, `describe_table`). Register once and Claude Code / Cursor call lookups directly instead of shelling out; the parsed index stays warm in memory between calls and is re-read only when `SYMBOLS.jsonl` changes. Read-only — it never writes to the project and never rebuilds the index, it reports staleness.
  ```bash
  claude mcp add ai-dev -- ai-dev-mcp --project .
  ```
  Deliberately a small fixed tool set: project symbols are *data returned by* these tools, never one tool declaration per symbol (which would push thousands of declarations into every request).
- Adapter and navigation rule text updated so agents actually reach for `api`/`snippet`/`callers` instead of reading files; `ai-dev-query` now reads its supported index version from the sibling indexer so the two can never drift on a format bump.
- **Removed `last-run.json` and delta tracking.** The index no longer writes a per-run added/modified/removed file, and `ai-dev query changed` / MCP `changed_files` are gone — use `ai-dev query map`, domain/file lookups, or git for orientation instead.
- **New always-on rule `00-core/10-minimal-change.mdc`.** Keeps diffs proportional to the request: default one file, no new layers/files for trivial work, explicit stop-and-explain before exceeding three files.

## 1.4.0

**Auto-update.** The kit now has a version (`VERSION`, installed to `~/.local/share/ai-dev-kit/VERSION`) and every project records the kit version that last synced it in `.ai/kit-version` (commit it). Plain `ai-dev .` detects a newer installed kit and automatically refreshes all kit-managed files — no more manual `ai-dev update` after upgrading. Locally modified rules are never overwritten automatically (listed as `kept:`); a stamp newer than the installed kit never downgrades.

- **Managed blocks in adapters.** `CLAUDE.md`, `AGENTS.md`, `.github/copilot-instructions.md`, and `.specify/memory/project-index.md` now carry kit content inside `<!-- ai-dev-kit:begin/end -->` markers. The kit rewrites only its block on updates; everything a project adds outside it is preserved forever. Pre-1.4 files are migrated on the first run: pristine kit copies (recognized by hash against every historically shipped version) are replaced; edited ones get the block appended below the project's own content with a notice.
- **`AGENTS.md` is the single canonical protocol file**; `CLAUDE.md` and the Specify adapter are now 2-line pointers to it. `.github/copilot-instructions.md` and `.specify/**` are only created when `.github/`/`.specify/` exist.
- **Seed manifest v2** (`{"schema":2,"kit_version":...,"rules":{...}}`, migrated transparently) plus **pruning**: rules retired from the kit or whose stack gate flipped off are deleted on update when still pristine.
- **`ai-dev query`** (new command, also `ai-dev query …`): side-effect-free exact lookups over the index — `symbol` (path:line + owning class + visibility + attributes), `route`, `hook`, `file`, `domain` (on-demand brief), `table` (columns from migrations), `env`, `changed` (delta since last index run), `map`. Replaces multi-file read chains with a few lines.
- **Single stack detector** (`detect_stack`) persisted in `manifest.json["stack"]` and exposed via `ai-dev-project-index --print-stack`; consumed by the rules gates. Detects Laravel, Livewire, Filament, Horizon, Inertia, Blade, Sanctum/Passport, tenancy packages, Symfony, WordPress (site / plugin repo / theme repo, block themes, WooCommerce), Pest/PHPUnit, PHPStan/Larastan/Psalm, Pint/PHP-CS-Fixer/PHPCS, composer scripts, and PSR-4 roots.
- **Index format 1.4.0** (old indexes rebuild automatically): symbols carry line numbers, owning class, visibility, PHP 8 attributes (`#[Locked]`, `#[Computed]`, …) and properties; route parser handles multi-line definitions, `Route::prefix()/name()->group()` nesting, `Route::controller()` groups, and route names; new on-demand outputs `SCHEMA.md` (schema folded from migrations), `FRAMEWORK.md` (events, policies/gates, queues, schedule), `HOOKS.md` (WordPress hooks/CPTs/REST routes — REST routes without `permission_callback` are flagged); file→test mapping (`tested_by`); env/config key inventory; delta tracking in `last-run.json`; PSR-4-aware domains for non-Laravel projects; Doctrine relations; nested `vendor/`/`node_modules` ignored at any depth; word-boundary responsibility matching (`LatestPost` is no longer a "test"); >1MB files skipped; `DOMAINS/*.md` capped at 100 rows; opt-in `--runtime` flag for `php artisan route:list --json` ground truth.
- **Stack-gated rule seeding rework** with per-file gates and new curated categories: `11-php` (modern PHP), `12-php-tooling` (quality gates, static analysis, formatting), `17-livewire`, `18-filament`, `25-wordpress` (architecture, security, data/performance, REST/AJAX, frontend/assets), `26-woocommerce` (HPOS-safe), plus `10-laravel/60-queues-horizon`, `70-multi-tenancy`, `30-api/10-sanctum`, `20-passport`, `20-database/30-non-eloquent-database`, `60-testing/10-pest`, `20-phpunit`. A WordPress or Symfony project no longer receives a single Laravel-flavored rule, and empty category directories are no longer created.
- **Always-on context cut ~58%** (~3,900 → ~1,650 tokens of always-on rules per task): the new-project bootstrap rule loads only when creating a project; the agent/model router compressed to a tier table (details moved into the `route-task` skill); five small always-on rules merged into one; security rules de-overlapped and scoped; frontend rule globs no longer attach to backend edits; `USER_RULES.txt` halved (seeded rules cover the rest). `tools/measure-context.py` measures any project and enforces a 2,000-token budget in `doctor.sh`.
- **Skills 27 → 30, agents 20 → 21**: merged 3 duplicate pairs (`investigate-n-plus-one`→`optimize-query`, `payment-integration`→`implement-payment-flow`, `update-project-rules`→`sync-project-rules`); new `wordpress-engineer` agent and `build-wp-plugin` (with copyable boilerplate assets), `build-wp-block`, `review-wp-security`, `build-livewire-component`, `build-filament-resource`, `setup-quality-tooling` (with `pint.json`/`phpstan.neon` assets) skills; `frontend-engineer`/`team-frontend-developer` now detect Blade/Livewire/Inertia/WordPress.
- **Spec-lite** for large features: `ai-dev spec <slug>` scaffolds `.ai/specs/NNN-slug/{spec,plan,tasks}.md` with `[NEEDS CLARIFICATION]` markers, simplicity/framework-direct gates, and the `[ID] [P] [Story]` task grammar (integrated into `plan-feature`).
- **Kit QA**: `tools/lint_kit.py` (frontmatter, skill name↔directory identity, trigger-style descriptions, dangling references) wired into `doctor.sh`.

## 1.3.0

- **`ai-dev update [projects...]`**: propagates kit rule updates into already-seeded projects. Seeding now
  records a content hash per rule in `.cursor/rules/.seed-manifest.json`; `update` refreshes copies the
  project never edited, keeps and lists customized ones (`--force` overwrites those too). Accepts multiple
  project paths.
- **Destructive database operations require explicit user approval** in any environment (`DROP`, `TRUNCATE`,
  `migrate:fresh`/`refresh`/`reset`, `db:wipe`, deleting DB files, redis flushes) — enforced in
  `USER_RULES.txt`, the always-on security rule, the migrations rule, and the database-engineer agent.
- Fixed `ai-dev-project-rules` domain discovery reading the removed `SYMBOLS.json` (now reads
  `SYMBOLS.jsonl`, with legacy fallback).
- Compressed the always-loaded rules (`USER_RULES.txt`, agent/model router, new-project stack, dynamic rule
  maintenance) — same constraints, ~1,100 fewer tokens per prompt.

## 1.2.0

Token-efficiency overhaul of the project intelligence index (index format version `1.2.0`; old-format
indexes are rebuilt automatically on the next run).

- **Tiered reading workflow.** All adapter files, agents, skills, and rules now instruct tools to read
  `PROJECT_MAP.md` first, then only the one relevant `DOMAINS/*.md` — instead of reading the entire
  index (`ROUTES.md`, `RELATIONS.md`, `FILES.md`, …) on every task. Those files are now on-demand only.
  On a ~120-file benchmark project this cuts the default per-task index read by ~93%.
- **`PROJECT_MAP.md` is now a self-sufficient tier-1 summary**: stack, domains, entry points, key files
  per domain, and the responsibility-code legend.
- **`SYMBOLS.json` → `SYMBOLS.jsonl`**: one compact JSON record per file, so exact class/method/route
  lookups are a single-line `grep` instead of a whole-file read (~46% smaller on disk too). The legacy
  `SYMBOLS.json` is removed automatically. Per-record `hash`/`size` fields dropped (hashes live in
  `manifest.json`).
- **`RELATIONS.md` lists project-internal imports only** (project PHP namespaces, relative/aliased JS
  imports) — framework/vendor noise is gone (~86% smaller); full import lists remain in `SYMBOLS.jsonl`.
- **`ROUTES.md` parses routes** into `Method | URI | Handler | File` instead of embedding up to 600
  raw characters of route definition per row.
- **`FILES.md` is a compact path → domain inventory**; per-file symbols live only in `DOMAINS/*.md`
  and `SYMBOLS.jsonl` instead of being duplicated.
- **Short responsibility codes** (`ctrl`, `model`, `svc`, `migr`, …) replace repeated long phrases in
  all generated tables, with the legend emitted once in `PROJECT_MAP.md`.

## 1.0.0

Initial release.

- **`ai-dev`**: a single command that initializes a project, builds/refreshes its intelligence index, and syncs its Cursor rules in one step. This is the only command normal use requires.
- **`ai-dev-init`**: scaffolds cross-tool adapters (`CLAUDE.md`, `AGENTS.md`, `.github/copilot-instructions.md`, `.specify/memory/project-index.md`, `.cursor/rules/00-project-index-first.mdc`). Never overwrites a file that already exists, so project/team edits are preserved across re-runs.
- **`ai-dev-project-index`**: builds and incrementally updates a persistent, deterministic project intelligence index at `.ai/project-index/` — file responsibilities, classes/functions/components/hooks, routes, imports/dependencies, Eloquent relations and tables, and a domain/module breakdown. Uses SHA-256 hashing to skip unchanged files and prunes ignored directories (`vendor/`, `node_modules/`, `.git/`, build output, etc.) during the directory walk instead of after it, so it stays fast on large projects. Output contains no timestamps, git metadata, or absolute machine-specific paths, so re-running it on unchanged source produces byte-identical files regardless of which machine or user generated it — safe to commit and share across a team without spurious diffs.
- **`ai-dev-project-rules`**: creates and maintains project-specific Cursor rules under `.cursor/rules/`, seeded on first run from a curated template library (security, performance, Laravel, Inertia/React, Blade, database, API design, testing, review) gated by detected stack, then evolved dynamically per project without a fixed file-type mapping table. Seeding never overwrites a rule that already exists.
- **Frontend stack is never assumed.** Blade and Inertia + React are equally supported, equally curated Laravel frontend choices. The stack is inferred from the user's explicit request or the project's existing convention, and asked for when genuinely ambiguous on a brand-new project — never defaulted.
- **`doctor.sh`** / **`uninstall.sh`**: health check and clean removal for the global install.
- 14 specialized agents (task routing, Laravel/backend/frontend/database/security/testing engineering, production incidents, code review, project intelligence, rule maintenance, new-project bootstrap) and 25 skills covering the Laravel engineering workflow, including both Blade and Inertia + React page implementation.
- `USER_RULES.txt`: global orchestration rules covering task routing, security, performance, and index-first behavior for every project.
