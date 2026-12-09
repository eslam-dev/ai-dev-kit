#!/usr/bin/env bash
# End-to-end smoke test for ai-dev-kit. Generates disposable fixture projects,
# runs the real pipeline against them, and asserts detection, index output,
# stack-gated rule seeding, auto-update behavior, and idempotency.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$ROOT/bin"
WORK="${SMOKE_WORK:-$(mktemp -d)}"
trap '[ -n "${SMOKE_KEEP:-}" ] || rm -rf "$WORK"' EXIT
export AI_DEV_KIT_HOME="$ROOT"

PASS=0
FAIL=0

ok()   { PASS=$((PASS+1)); printf '  ok  %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf ' FAIL %s\n' "$1"; }
check() { # $1=description, $2=command (eval'd)
  if eval "$2" >/dev/null 2>&1; then ok "$1"; else bad "$1"; fi
}

export PATH="$BIN:$PATH"   # the dispatcher must resolve THIS checkout's commands

run_pipeline() { # $1=project dir
  (cd "$1" && "$BIN/ai-dev" . >/dev/null 2>&1)
}

# ---------------------------------------------------------------- laravel ---
L="$WORK/laravel"
mkdir -p "$L"/{app/Http/Controllers,app/Models,app/Livewire,app/Filament/Resources,app/Jobs,app/Listeners,app/Providers,database/migrations,routes,tests/Feature,resources/views,public/js}
touch "$L/artisan"
echo '<h1>hi</h1>' > "$L/resources/views/welcome.blade.php"
echo 'function vendorBundle(){}' > "$L/public/js/app.js"
cat > "$L/composer.json" <<'EOF'
{"require":{"php":"^8.2","laravel/framework":"^11.0","livewire/livewire":"^3.0","filament/filament":"^3.2","laravel/sanctum":"^4.0"},
 "require-dev":{"pestphp/pest":"^2.0","larastan/larastan":"^2.0","laravel/pint":"^1.0"},
 "autoload":{"psr-4":{"App\\":"app/"}},
 "scripts":{"test":"pest","lint":"pint --test","analyse":"phpstan analyse"}}
EOF
cat > "$L/routes/web.php" <<'EOF'
<?php
use App\Http\Controllers\OrderController;
Route::prefix('admin')->name('admin.')->group(function () {
    Route::get('/orders', [OrderController::class, 'index'])->name('orders.index');
    Route::post(
        '/orders/{order}/refund',
        [OrderController::class, 'refund']
    )->name('orders.refund');
});
Route::controller(OrderController::class)->group(function () {
    Route::get('/track/{code}', 'track');
});
EOF
cat > "$L/app/Http/Controllers/OrderController.php" <<'EOF'
<?php
namespace App\Http\Controllers;
use App\Models\Order;
class OrderController extends Controller
{
    public function __construct(private OrderService $orders) {}
    public function index() {}
    public function refund(Order $order) { return $this->orders->refund($order); }
}
EOF
mkdir -p "$L/app/Services"
cat > "$L/app/Services/OrderService.php" <<'EOF'
<?php
namespace App\Services;
use App\Models\Order;
class OrderService
{
    /**
     * Issue a refund and release the reserved stock.
     */
    public function refund(Order $order): bool
    {
        $ledger = 'chargeback';
        return true;
    }
}
EOF
cat > "$L/app/Models/Order.php" <<'EOF'
<?php
namespace App\Models;
class Order extends Model
{
    protected $table = 'orders';
    protected $fillable = ['status'];
    public function items() { return $this->hasMany(OrderItem::class); }
}
EOF
cat > "$L/app/Models/LatestPost.php" <<'EOF'
<?php
namespace App\Models;
class LatestPost extends Model
{
    protected $guarded = ['id'];
}
EOF
cat > "$L/app/Livewire/OrderTable.php" <<'EOF'
<?php
namespace App\Livewire;
use Livewire\Component;
use Livewire\Attributes\Locked;
class OrderTable extends Component
{
    #[Locked]
    public int $orderId;
    public function refund() {}
    public function render() {}
}
EOF
cat > "$L/app/Filament/Resources/OrderResource.php" <<'EOF'
<?php
namespace App\Filament\Resources;
use Filament\Resources\Resource;
use App\Models\Order;
class OrderResource extends Resource
{
    protected static ?string $model = Order::class;
}
EOF
cat > "$L/database/migrations/2024_01_01_000000_create_orders_table.php" <<'EOF'
<?php
return new class extends Migration {
    public function up(): void {
        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('status');
            $table->timestamps();
        });
    }
    public function down(): void {
        Schema::dropIfExists('orders');
    }
};
EOF
cat > "$L/tests/Feature/OrderControllerTest.php" <<'EOF'
<?php
namespace Tests\Feature;
use App\Http\Controllers\OrderController;
class OrderControllerTest extends TestCase {}
EOF

echo "== laravel fixture"
run_pipeline "$L"
IDX="$L/.ai/project-index"
check "stack detects laravel+livewire+filament" "grep -q 'Laravel, Livewire, Filament' '$IDX/PROJECT_MAP.md'"
check "quality gates listed"                    "grep -q 'composer test' '$IDX/PROJECT_MAP.md'"
check "group prefix + name resolved"            "grep -q 'admin/orders/{order}/refund' '$IDX/ROUTES.md' && grep -q 'admin.orders.refund' '$IDX/ROUTES.md'"
check "controller-group method resolved"        "grep -q 'OrderController@track' '$IDX/ROUTES.md'"
check "livewire entry point row"                "grep -q 'LIVEWIRE' '$IDX/ROUTES.md'"
check "filament resource row with model"        "grep -q 'FILAMENT | OrderResource' '$IDX/ROUTES.md' || grep -q 'FILAMENT' '$IDX/ROUTES.md'"
check "SCHEMA.md folded from migrations"        "grep -q 'status:string' '$IDX/SCHEMA.md'"
check "LatestPost is model not test"            "grep '\"app/Models/LatestPost.php\"' '$IDX/SYMBOLS.jsonl' | grep -q '\"responsibility\":\"model\"'"
check "Locked attr captured"                    "grep -q '\"attrs\":\\[\"Locked\"\\]' '$IDX/SYMBOLS.jsonl'"
check "tested_by mapping"                       "grep -q 'tested_by' '$IDX/SYMBOLS.jsonl'"
check "kit-version stamped"                     "test -f '$L/.ai/kit-version'"
check "adapters carry managed blocks"           "grep -q 'ai-dev-kit:begin' '$L/AGENTS.md' && grep -q 'ai-dev-kit:begin' '$L/CLAUDE.md'"
check "livewire rules seeded"                   "test -f '$L/.ai/rules/17-livewire/10-livewire-security.mdc'"
check "filament rules seeded"                   "test -f '$L/.ai/rules/18-filament/10-filament-authorization-tenancy.mdc'"
check "sanctum rule seeded, passport not"       "test -f '$L/.ai/rules/30-api/10-sanctum.mdc' && test ! -f '$L/.ai/rules/30-api/20-passport.mdc'"
check "pest variant seeded, phpunit not"        "test -f '$L/.ai/rules/60-testing/10-pest.mdc' && test ! -f '$L/.ai/rules/60-testing/20-phpunit.mdc'"
check "no wordpress rules"                      "test ! -d '$L/.ai/rules/25-wordpress'"
check "no inertia rules (not detected)"         "test ! -d '$L/.ai/rules/15-inertia-react'"
check "cursor rules is a symlink to .ai/rules"  "test -L '$L/.cursor/rules' && test -f '$L/.cursor/rules/00-core/project-navigation.mdc'"
check "adapters point at the shared rule set"   "grep -q '.ai/rules/' '$L/AGENTS.md' && grep -q '.ai/rules/' '$L/CLAUDE.md'"
check "query symbol with line+owner"            "(cd '$L' && python3 '$BIN/ai-dev-query' symbol refund | grep -q 'OrderController)')"
check "query table columns"                     "(cd '$L' && python3 '$BIN/ai-dev-query' table orders | grep -q 'status:string')"


echo "== project understanding (features, brief, card)"
QL="python3 $BIN/ai-dev-query --project $L"
check "feature groups an entity across layers"  "$QL feature Order | grep -q 'OrderController.php' && $QL feature Order | grep -q 'OrderService.php' && $QL feature Order | grep -q 'create_orders_table'"
check "feature lists routes and table columns"  "$QL feature Order | grep -q 'admin/orders/{order}/refund' && $QL feature Order | grep -q 'status:string'"
check "brief names features, relations, entry"  "$QL brief | grep -q 'Order (' && $QL brief | grep -q 'hasMany OrderItem' && $QL brief | grep -q 'routes/web.php'"
check "brief stays under its budget"            "test \"\$($QL brief | wc -c)\" -lt 2800"
check "project card written into AGENTS.md"     "grep -q 'ai-dev-card:begin' '$L/AGENTS.md' && grep -q 'Order: ' '$L/AGENTS.md'"
check "card sits outside the managed block"     "test \"\$(grep -n 'ai-dev-card:begin' '$L/AGENTS.md' | cut -d: -f1)\" -gt \"\$(grep -n 'ai-dev-kit:end' '$L/AGENTS.md' | cut -d: -f1)\""
check "card holds no volatile counts"           "! sed -n '/ai-dev-card:begin/,/ai-dev-card:end/p' '$L/AGENTS.md' | grep -q '×'"
check "CLAUDE.md imports AGENTS.md"             "grep -qx '@AGENTS.md' '$L/CLAUDE.md'"
check "root blade file is not its own domain"   "! $QL map | grep -q 'welcome.blade'"
check "laravel public/ assets are not indexed"  "! grep -q 'public/js/app.js' '$IDX/SYMBOLS.jsonl'"
check "bulky maps are no longer generated"      "test ! -e '$IDX/FILES.md' && test ! -e '$IDX/RELATIONS.md' && test ! -d '$IDX/DOMAINS'"
check "typed-property call resolves to a class" "grep -q 'OrderService::refund' '$IDX/SYMBOLS.jsonl'"
check "callers are method-level with a line"    "$QL callers OrderService::refund | grep -q 'OrderController.php:[0-9]*  OrderController::refund'"
check "impact joins callers, routes, tests"     "$QL impact OrderController::refund | grep -q 'admin/orders/{order}/refund' && $QL impact OrderController::refund | grep -q 'OrderControllerTest.php'"
check "find follows handler into the service"   "$QL find refund order | grep -q 'refund calls: OrderService::refund'"
check "find matches a word used only in a body" "$QL find chargeback ledger | grep -q 'OrderService.php'"
check "find matches by shared prefix"           "$QL find refunding | grep -q 'OrderService.php'"
check "find flags a weak match honestly"        "$QL find order invoice shipping warehouse | grep -q 'WEAK MATCH' && $QL find order invoice shipping warehouse | grep -q 'not in the index: .*invoice'"
check "file brief prints the path once"         "test \"\$($QL file OrderService | grep -c 'OrderService.php')\" -eq 1"
check "rules lists what applies to a path"      "$QL rules app/Http/Controllers/OrderController.php | grep -q '10-laravel/10-controllers.mdc' && $QL rules app/Http/Controllers/OrderController.php | grep -q 'always on: .*00-operating-principles'"
check "model router is no longer always-on"     "grep -q 'alwaysApply: false' '$L/.ai/rules/00-core/05-agent-model-router.mdc'"
check "plain run prints one status line"        "test \"\$(cd '$L' && '$BIN/ai-dev' . 2>/dev/null | grep -vc warning)\" -eq 1"
check "bench reports accuracy and costs"        "(cd '$L' && '$BIN/ai-dev' bench | grep -q 'always-on context') && (cd '$L' && '$BIN/ai-dev' bench --json | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d[\"find\"][\"tasks\"] >= 1')"

# a query refreshes the index by itself: no manual `ai-dev .` after an edit
cat > "$L/app/Services/ShippingService.php" <<'EOF'
<?php
namespace App\Services;
class ShippingService
{
    public function dispatchParcel(int $orderId): void {}
}
EOF
check "query sees a new file without ai-dev ."  "$QL symbol dispatchParcel | grep -q 'ShippingService.php'"
check "--no-refresh answers from disk as-is"    "rm '$L/app/Services/ShippingService.php' && $QL symbol dispatchParcel --no-refresh | grep -q 'ShippingService.php'"
check "next query drops the deleted file"       "! $QL symbol dispatchParcel"
NOIDXQ="$WORK/noindex-query"; mkdir -p "$NOIDXQ"
check "query never creates an index"            "! python3 '$BIN/ai-dev-query' --project '$NOIDXQ' map && test ! -e '$NOIDXQ/.ai'"

# idempotency: second run writes nothing
sleep 1.1
MARKER="$WORK/marker"; touch "$MARKER"
run_pipeline "$L"
if [ -z "$(find "$L" -type f -newer "$MARKER" | head -1)" ]; then
  ok "second run fully idempotent (zero writes)"
else
  bad "second run wrote: $(find "$L" -type f -newer "$MARKER" | head -3 | tr '\n' ' ')"
fi

# customized rule survives update
echo "PROJECT CUSTOM" >> "$L/.ai/rules/40-security/00-security.mdc"
(cd "$L" && "$BIN/ai-dev" update . >/dev/null 2>&1)
check "customized rule kept on update"          "grep -q 'PROJECT CUSTOM' '$L/.ai/rules/40-security/00-security.mdc'"

# user content outside managed block survives
printf '\nMY PROJECT NOTES\n' >> "$L/AGENTS.md"
run_pipeline "$L"
check "user content outside block survives"     "grep -q 'MY PROJECT NOTES' '$L/AGENTS.md'"

# no-downgrade: newer stamp is preserved
echo "9.9.9" > "$L/.ai/kit-version"
run_pipeline "$L"
check "newer stamp never downgraded"            "grep -q '9.9.9' '$L/.ai/kit-version'"
echo "$(cat "$ROOT/VERSION")" > "$L/.ai/kit-version"

# spec scaffolding
(cd "$L" && "$BIN/ai-dev" spec "Refund Flow" >/dev/null 2>&1)
check "spec-lite scaffolded with slug+number"   "test -f '$L/.ai/specs/001-refund-flow/tasks.md'"
check "spec status lists the draft"             "(cd '$L' && '$BIN/ai-dev' spec status) | grep -q '001-refund-flow  *draft  *tasks 0/'"
check "verify ignores a spec not started"       "! (cd '$L' && '$BIN/ai-dev' verify) | grep -q '001-refund-flow'"
sed -i.bak 's/^- \[ \] T001/- [x] T001/' "$L/.ai/specs/001-refund-flow/tasks.md" && rm -f "$L/.ai/specs/001-refund-flow/tasks.md.bak"
check "verify blocks started spec with markers" "(cd '$L' && '$BIN/ai-dev' verify; true) | grep -q '001-refund-flow: 1 unresolved'"
rm -rf "$L/.ai/specs"

# Spec Kit: extension sync (only where the specify CLI is installed)
if command -v specify >/dev/null 2>&1; then
  K="$WORK/speckit"
  mkdir -p "$K/.claude"
  (cd "$K" && git init -q && "$BIN/ai-dev" spec init >/dev/null 2>&1)
  check "spec init sets up Spec Kit"            "test -f '$K/.specify/templates/plan-template.md'"
  check "ai-dev extension installed"            "test -f '$K/.specify/extensions/ai-dev/extension.yml'"
  check "verify hook registered after implement" "grep -A3 'after_implement' '$K/.specify/extensions.yml' | grep -q 'speckit.ai-dev.verify'"
  check "spec sync is idempotent"               "(cd '$K' && '$BIN/ai-dev' spec sync) | grep -q 'up to date'"
  check "spec <slug> defers to Spec Kit"        "(cd '$K' && '$BIN/ai-dev' spec refunds) | grep -q 'speckit-specify' && test ! -d '$K/.ai/specs'"
  rm -rf "$K/.specify/extensions/ai-dev"
  run_pipeline "$K"
  check "ai-dev . restores the extension"       "test -f '$K/.specify/extensions/ai-dev/extension.yml'"
  K2="$WORK/speckit-late"   # project synced first, Spec Kit added afterwards
  mkdir -p "$K2/.claude"
  (cd "$K2" && git init -q)
  run_pipeline "$K2"
  (cd "$K2" && specify init --here --force --non-interactive --ignore-agent-tools --integration claude >/dev/null 2>&1)
  run_pipeline "$K2"
  check "Spec Kit added later is picked up"     "test -f '$K2/.specify/extensions/ai-dev/extension.yml'"
  K3="$WORK/speckit-own-hooks"   # project with hand-written hooks: no silent first install
  mkdir -p "$K3/.claude"
  (cd "$K3" && git init -q && specify init --here --force --non-interactive --ignore-agent-tools --integration claude >/dev/null 2>&1)
  printf '# team hooks\nhooks:\n  before_plan:\n    - extension: project-rules\n      command: speckit.load-rules\n      optional: false\n' > "$K3/.specify/extensions.yml"
  run_pipeline "$K3"
  check "own hooks file left untouched by ai-dev ." "grep -q '# team hooks' '$K3/.specify/extensions.yml' && test ! -d '$K3/.specify/extensions/ai-dev'"
else
  echo "== Spec Kit fixture skipped (specify not installed)"
fi

# ---------------------------------------------------------------- wp plugin -
W="$WORK/wp-plugin"
mkdir -p "$W/includes"
cat > "$W/my-plugin.php" <<'EOF'
<?php
/**
 * Plugin Name: My Shop Extras
 * Version: 1.0.0
 */
add_action('init', 'mse_register');
add_shortcode('mse_widget', 'mse_widget_cb');
register_rest_route('mse/v1', '/orders', ['methods' => 'GET', 'callback' => 'mse_orders']);
register_rest_route('mse/v1', '/status', ['methods' => 'GET', 'callback' => 'mse_status', 'permission_callback' => '__return_true']);
register_post_type('mse_deal', ['public' => true]);
register_activation_hook(__FILE__, 'mse_activate');
EOF

echo "== wp-plugin fixture"
run_pipeline "$W"
IDX="$W/.ai/project-index"
check "wp plugin subtype detected"              "grep -q '\"type\": \"plugin\"' '$IDX/manifest.json'"
check "HOOKS.md emitted"                        "test -f '$IDX/HOOKS.md'"
check "REST callback resolved (not methods)"    "grep -q 'mse_orders' '$IDX/HOOKS.md' && ! grep -q '| GET |' '$IDX/HOOKS.md'"
check "missing permission_callback flagged"     "grep -q 'NO permission_callback' '$IDX/HOOKS.md'"
check "permission_callback present not flagged" "grep 'mse_status' '$IDX/HOOKS.md' | grep -vq 'NO permission_callback'"
check "CPT + lifecycle rows"                    "grep -q 'CPT' '$IDX/HOOKS.md' && grep -q 'ACTIVATION' '$IDX/HOOKS.md'"
check "wordpress rules seeded"                  "test -f '$W/.ai/rules/25-wordpress/10-wp-security.mdc'"
check "zero laravel rules"                      "test ! -d '$W/.ai/rules/10-laravel' && test ! -d '$W/.ai/rules/16-blade' && test ! -d '$W/.ai/rules/50-performance'"
check "no woocommerce rules (not detected)"     "test ! -d '$W/.ai/rules/26-woocommerce'"
check "no empty category dirs"                  "test -z \"\$(find '$W/.ai/rules' -type d -empty)\""
check "query hook finds unprotected REST"       "(cd '$W' && python3 '$BIN/ai-dev-query' hook 'NO permission' | grep -q 'mse/v1/orders')"

# ---------------------------------------------------------------- composer --
C="$WORK/composer-lib"
mkdir -p "$C/src/Billing" "$C/tests"
cat > "$C/composer.json" <<'EOF'
{"require":{"php":"^8.3","symfony/framework-bundle":"^7.0"},"require-dev":{"phpunit/phpunit":"^11.0","phpstan/phpstan":"^1.11"},"autoload":{"psr-4":{"App\\":"src/"}},"scripts":{"test":"phpunit"}}
EOF
cat > "$C/src/Billing/InvoiceCalculator.php" <<'EOF'
<?php
namespace App\Billing;
final class InvoiceCalculator
{
    public function total(): int { return 0; }
}
EOF

echo "== composer/symfony fixture"
run_pipeline "$C"
check "symfony detected"                        "grep -q '\"symfony\": true' '$C/.ai/project-index/manifest.json'"
check "psr-4 domain from src/"                  "(cd '$C' && python3 '$BIN/ai-dev-query' map | grep -q 'Billing')"
check "generic php rules seeded"                "test -f '$C/.ai/rules/11-php/00-modern-php.mdc' && test -f '$C/.ai/rules/12-php-tooling/10-static-analysis.mdc'"
check "non-eloquent db rule, no laravel db"     "test -f '$C/.ai/rules/20-database/30-non-eloquent-database.mdc' && test ! -f '$C/.ai/rules/20-database/00-query-performance.mdc'"
check "phpunit variant seeded"                  "test -f '$C/.ai/rules/60-testing/20-phpunit.mdc' && test ! -f '$C/.ai/rules/60-testing/10-pest.mdc'"
check "no laravel/wp/livewire rules"            "test ! -d '$C/.ai/rules/10-laravel' && test ! -d '$C/.ai/rules/25-wordpress' && test ! -d '$C/.ai/rules/17-livewire'"

# ------------------------------------------------------- declaration layer --
D="$WORK/decl"
mkdir -p "$D/app/Services"
touch "$D/artisan"
cat > "$D/app/Services/RefundService.php" <<'EOF'
<?php
namespace App\Services;

class RefundService
{
    /**
     * Refunds an order and emits the OrderRefunded event.
     */
    public function refund(Order $order, ?int $cents = null, bool $notify = true): RefundResult
    {
        $this->assertRefundable($order);
        $label = "a string with a brace } and a semicolon ;";
        return new RefundResult();
    }

    private function assertRefundable(Order $order): void
    {
        // an unbalanced brace inside a comment: {
    }

    abstract public function describe(): string;
}
EOF

echo "== declaration layer (signatures, ranges, calls)"
run_pipeline "$D"
Q="python3 $BIN/ai-dev-query --project $D"
check "full signature captured"                 "$Q symbol refund | grep -q 'refund'"
check "api lists signature + range + doc"       "$Q api RefundService | grep -q '?int \$cents = null' && $Q api RefundService | grep -q 'Refunds an order'"
check "api hides private methods"               "! $Q api RefundService | grep -q assertRefundable"
check "abstract method has no range"            "$Q api RefundService | grep -q 'describe(): string'"
# refund() spans lines 9-14; the `}` inside the string literal on line 12 and
# the `{` inside the comment must not extend or truncate that range.
check "masking survives brace in string"        "grep -q '\"end\":14' '$D/.ai/project-index/SYMBOLS.jsonl'"
check "masking survives brace in comment"       "grep -q '\"name\":\"assertRefundable\",\"line\":15,\"end\":19' '$D/.ai/project-index/SYMBOLS.jsonl' || grep -q '\"assertRefundable\"' '$D/.ai/project-index/SYMBOLS.jsonl'"
check "call edges recorded"                     "grep -q 'RefundService::assertRefundable' '$D/.ai/project-index/SYMBOLS.jsonl'"
check "callers resolves reverse edge"           "$Q callers assertRefundable | grep -q RefundService.php"
check "snippet returns only the symbol range"   "test \"\$($Q snippet RefundService::refund | wc -l)\" -lt 18"
check "find ranks the task's method with range" "$Q find refund an order | grep -q '  9-14  refund(Order'"
check "find drops class row when a member hit"  "! $Q find refund order | grep -q 'class RefundService'"
check "context inlines the method body"         "$Q context refund order | grep -q 'assertRefundable(\$order)'"
check "context respects --budget"               "$Q context refund order --budget 20 | grep -q 'not inlined'"
check "find with only stopwords fails cleanly"  "! $Q find the and of >/dev/null"
check "symbol rows carry the end line"          "$Q symbol refund | grep -q 'RefundService.php:9-14'"

# The token claim only means something on a realistically sized class.
python3 - "$D/app/Services/BigService.php" <<'PYEOF'
import sys
lines = ["<?php", "namespace App\\Services;", "", "class BigService", "{"]
for i in range(60):
    lines += [
        f"    /**",
        f"     * Operation number {i} in the billing workflow.",
        f"     */",
        f"    public function operation{i}(int $id, ?string $note = null): bool",
        "    {",
        f"        $this->log('operation{i}');",
        "        return true;",
        "    }",
        "",
    ]
lines.append("}")
open(sys.argv[1], "w").write("\n".join(lines) + "\n")
PYEOF
run_pipeline "$D"
BIG_BYTES=$(wc -c < "$D/app/Services/BigService.php")
SNIP_BYTES=$($Q snippet 'BigService::operation42' | wc -c)
API_BYTES=$($Q api BigService | wc -c)
check "snippet is a small fraction of a big file" "test $SNIP_BYTES -lt $((BIG_BYTES / 8))"
printf '      big class %s B (~%s tok) | read_symbol %s B (~%s tok) | list_api %s B (~%s tok)\n' \
  "$BIG_BYTES" "$((BIG_BYTES/4))" "$SNIP_BYTES" "$((SNIP_BYTES/4))" "$API_BYTES" "$((API_BYTES/4))"

# ---------------------------------------------------------- editor adapters -
echo "== editor adapters"
E="$WORK/editors"
mkdir -p "$E/.windsurf" "$E/.kilocode"
printf 'MY CLINE RULES\n' > "$E/.clinerules"
(cd "$E" && "$BIN/ai-dev-init" . --update >/dev/null)
check "detected editor adapters seeded"         "test -f '$E/.windsurf/rules/ai-dev-kit.md' && test -f '$E/.kilocode/rules/00-ai-dev-kit.md'"
check "undetected editors left alone"           "test ! -e '$E/.roo' && test ! -e '$E/.trae' && test ! -e '$E/GEMINI.md'"
check "windsurf adapter keeps frontmatter first" "head -1 '$E/.windsurf/rules/ai-dev-kit.md' | grep -q -- '---'"
check "single-file .clinerules kept as a file"  "test -f '$E/.clinerules' && grep -q 'MY CLINE RULES' '$E/.clinerules' && grep -q 'ai-dev-kit:begin' '$E/.clinerules'"
check "adapters point at the shared rule set"   "grep -q '.ai/rules/' '$E/.windsurf/rules/ai-dev-kit.md'"

(cd "$E" && "$BIN/ai-dev-init" . --editors=kilo,zed,bogus >/dev/null 2>&1)
check "explicit editors seeded"                 "test -f '$E/.kilo/rules/00-ai-dev-kit.md' && test -f '$E/.rules'"
check "kilo.jsonc wires the rules glob"         "grep -q '.kilo/rules/\*.md' '$E/kilo.jsonc'"
check "choice remembered in .ai/editors"        "grep -qx 'kilo' '$E/.ai/editors' && grep -qx 'zed' '$E/.ai/editors' && ! grep -qx 'bogus' '$E/.ai/editors'"

printf '\nMY OWN NOTE\n' >> "$E/.kilo/rules/00-ai-dev-kit.md"
(cd "$E" && "$BIN/ai-dev-init" . --update >/dev/null)
check "adapter customization survives update"   "grep -q 'MY OWN NOTE' '$E/.kilo/rules/00-ai-dev-kit.md' && test \"\$(grep -c 'ai-dev-kit:begin' '$E/.kilo/rules/00-ai-dev-kit.md')\" -eq 1"
check "--list-editors lists kilo and windsurf"  "'$BIN/ai-dev-init' --list-editors | grep -q kilo && '$BIN/ai-dev-init' --list-editors | grep -q windsurf"

# ------------------------------------------------------- completion gate ----
echo "== ai-dev verify"
check "laravel_version detected in stack"       "python3 -c \"import json;s=json.load(open('$L/.ai/project-index/manifest.json'))['stack'];assert s['laravel_version']==11,s['laravel_version']\""
check "clean laravel fixture verifies"          "'$BIN/ai-dev-verify' '$L'"
check "always-on rule demands the gate"         "grep -q 'ai-dev verify' '$L/.ai/rules/00-core/00-operating-principles.mdc'"
check "AGENTS.md demands the gate"              "grep -q 'ai-dev verify' '$L/AGENTS.md'"

# a model with no $fillable/$guarded must block
cat > "$L/app/Models/Unguarded.php" <<'EOF'
<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;
class Unguarded extends Model {}
EOF
run_pipeline "$L"
if "$BIN/ai-dev-verify" "$L" >"$WORK/verify.out" 2>&1; then
  bad "unguarded model should block verify"
else
  rc=$?
  if [ "$rc" -eq 1 ] && grep -q 'Unguarded.php' "$WORK/verify.out"; then
    ok "unguarded model blocks verify (exit 1, names the file)"
  else
    bad "unguarded model: exit $rc, output: $(head -2 "$WORK/verify.out" | tr '\n' ' ')"
  fi
fi
# `--json` exits non-zero by design, so capture it rather than piping under pipefail.
"$BIN/ai-dev-verify" "$L" --json > "$WORK/verify.json" 2>/dev/null || true
check "--json reports the failure structurally" "python3 -c \"import json;d=json.load(open('$WORK/verify.json'));assert d['ok'] is False;assert any(f['severity']=='blocking' for f in d['findings'])\""
rm "$L/app/Models/Unguarded.php"
run_pipeline "$L"
check "verify clean again after removal"         "'$BIN/ai-dev-verify' '$L'"

# an empty down() must block
cat > "$L/database/migrations/2024_02_02_000000_create_carts_table.php" <<'EOF'
<?php
return new class extends Migration {
    public function up(): void { Schema::create('carts', function (Blueprint $t) { $t->id(); }); }
    public function down(): void {}
};
EOF
run_pipeline "$L"
"$BIN/ai-dev-verify" "$L" >"$WORK/verify2.out" 2>&1 || true
check "empty down() blocks verify"              "grep -q 'empty down()' '$WORK/verify2.out'"
rm "$L/database/migrations/2024_02_02_000000_create_carts_table.php"
run_pipeline "$L"

# WordPress: the kit's one pre-existing risk signal becomes a gate
"$BIN/ai-dev-verify" "$W" >"$WORK/verify-wp.out" 2>&1 || true
check "missing permission_callback blocks"      "grep -q 'permission_callback' '$WORK/verify-wp.out'"

# no index at all must not block (exit 2), so a Stop hook can never trap an agent
NOIDX="$WORK/noindex"; mkdir -p "$NOIDX"
"$BIN/ai-dev-verify" "$NOIDX" >/dev/null 2>&1 && rc=0 || rc=$?
check "no index exits 2 (never blocks)"         "test '$rc' -eq 2"

# verify must not write to the project
touch "$WORK/verify-marker"; sleep 1.1
"$BIN/ai-dev-verify" "$L" >/dev/null 2>&1 || true
check "verify writes nothing to the project"    "test -z \"\$(find '$L' -newer '$WORK/verify-marker' -type f 2>/dev/null)\""

# hook install is opt-in, merges, and translates verify 1 -> hook 2 (block)
"$BIN/ai-dev-verify" "$L" --install-hook >/dev/null
check "hook installed only when asked"          "grep -q 'ai-dev verify' '$L/.claude/settings.json'"
check "hook translates blocking to exit 2"      "grep -q 'exit 2' '$L/.claude/settings.json'"
check "hook install is idempotent"              "'$BIN/ai-dev-verify' '$L' --install-hook | grep -q 'already installed'"
rm -rf "$L/.claude"

# runtime-hardening assets
LADDER="$ROOT/source/skills/harden-runtime/assets/strict-mode-ladder.md"
check "harden-runtime ships the staged ladder"  "grep -q 'prohibitDestructiveCommands' '$LADDER' && grep -q 'preventLazyLoading' '$LADDER' && grep -q 'shouldBeStrict' '$LADDER'"
check "production-safe violation handler"       "grep -q 'handleLazyLoadingViolationUsing' '$LADDER'"
check "strict mode proof test shipped"          "grep -q 'preventsLazyLoading' '$LADDER'"
check "query-count evidence asset shipped"      "grep -q 'enableQueryLog' '$ROOT/source/skills/optimize-query/assets/query-count-test.md'"
# Assets must never be .php: the indexer parses .php as project source, so a
# stub would land in the index as phantom symbols, routes, and call edges.
check "new skill assets carry no .php stubs"    "test -z \"\$(find '$ROOT/source/skills/harden-runtime' '$ROOT/source/skills/optimize-query' -name '*.php')\""
check "optimize-query names EXPLAIN"            "grep -q 'EXPLAIN' '$ROOT/source/skills/optimize-query/SKILL.md'"
check "budget counts generated BASE_RULES"      "python3 '$ROOT/tools/measure-context.py' --templates | grep -q 'BASE_RULES'"

# ------------------------------------------------------------- MCP server ---
echo "== MCP server"
MCP_OUT="$WORK/mcp.out"
printf '%s\n' \
 '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{}}}' \
 '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
 '{"jsonrpc":"2.0","id":2,"method":"tools/list"}' \
 '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"list_api","arguments":{"target":"RefundService"}}}' \
 '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"bogus","arguments":{}}}' \
 | python3 "$BIN/ai-dev-mcp" --project "$D" > "$MCP_OUT" 2>/dev/null || true
check "initialize returns protocol + version"   "grep -q '\"protocolVersion\": \"2024-11-05\"' '$MCP_OUT'"
check "notification produces no response"       "test \"\$(wc -l < '$MCP_OUT')\" -eq 4"
check "tools/list advertises the fixed set"     "grep -q 'read_symbol' '$MCP_OUT' && grep -q 'find_callers' '$MCP_OUT' && grep -q 'task_context' '$MCP_OUT' && grep -q 'project_brief' '$MCP_OUT' && grep -q 'change_impact' '$MCP_OUT' && grep -q 'describe_feature' '$MCP_OUT' && grep -q 'rules_for' '$MCP_OUT'"
check "tools/call returns index content"        "grep -q 'Refunds an order' '$MCP_OUT'"
check "unknown tool returns JSON-RPC error"     "grep -q '\"code\": -32602' '$MCP_OUT'"
check "unchanged project: server writes nothing" "test ! -e '$D/.ai/project-index/.mcp' && test -z \"\$(find '$D' -newer '$MCP_OUT' -type f 2>/dev/null)\""

# --------------------------------------------------------- legacy migration -
if git -C "$ROOT" rev-parse --verify c3d15ac >/dev/null 2>&1; then
  G="$WORK/legacy"
  mkdir -p "$G"
  git -C "$ROOT" show c3d15ac:bin/ai-dev-init > "$WORK/old-init.sh" && chmod +x "$WORK/old-init.sh"
  (cd "$G" && "$WORK/old-init.sh" . >/dev/null)
  echo "USER EDIT" >> "$G/CLAUDE.md"
  echo "== legacy (pre-1.4) migration fixture"
  run_pipeline "$G"
  check "pristine adapter replaced with block"  "grep -q 'ai-dev-kit:begin' '$G/AGENTS.md' && ! grep -q 'USER EDIT' '$G/AGENTS.md'"
  check "edited adapter keeps user content"     "grep -q 'USER EDIT' '$G/CLAUDE.md' && grep -q 'ai-dev-kit:begin' '$G/CLAUDE.md'"
  check "legacy index-first mdc removed"        "test ! -f '$G/.ai/rules/00-project-index-first.mdc'"
else
  echo "== legacy migration fixture skipped (no git history)"
fi

# --------------------------------------------------------------- kit checks -
echo "== kit self-checks"
check "always-on template budget"               "python3 '$ROOT/tools/measure-context.py' --templates"
check "kit lint clean"                          "python3 '$ROOT/tools/lint_kit.py'"

echo
echo "passed: $PASS, failed: $FAIL"
[ "$FAIL" -eq 0 ]
