#!/usr/bin/env bash
# Runs every check that works outside Roblox Studio. Usage: ./scripts/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
RUNNER=tools/luau-runner/target/release/luau-runner
if [ ! -x "$RUNNER" ]; then
  echo "Building the Luau test runner (needs Rust/cargo)..."
  (cd tools/luau-runner && cargo build --release --quiet)
fi
echo "== Syntax check (all .luau files)"
"$RUNNER" --check $(find src tests tools -name '*.luau' -not -path '*/target/*')
echo "== Unit tests"
"$RUNNER" tests/run_all.luau
echo "== Headless smoke tests (Roblox API mock)"
"$RUNNER" tests/smoke/run_smoke.luau
echo "== Server end-to-end (real services, mocked Roblox, virtual time)"
"$RUNNER" tests/smoke/run_server_e2e.luau
echo "== HUD layout across device sizes"
"$RUNNER" tests/smoke/run_layout.luau | grep -v '^      '
echo "== Bot playtest (4 bots x 90 virtual minutes, real server code on the mock)"
"$RUNNER" tools/bot_playtest.luau > docs/bot_playtest_output.txt || { cat docs/bot_playtest_output.txt; exit 1; }
tail -n 3 docs/bot_playtest_output.txt
echo "== Economy simulation"
"$RUNNER" tools/economy_sim.luau > docs/economy_sim_output.txt
tail -n 30 docs/economy_sim_output.txt
echo "== Recipe catalog doc (regenerated from config)"
"$RUNNER" tools/gen_recipe_catalog.luau > docs/RECIPE_CATALOG.md
echo "docs/RECIPE_CATALOG.md: $(grep -c '^| \*\*' docs/RECIPE_CATALOG.md) recipes"
echo "== Audio manifest covers every ID in Config/Audio.luau"
missing=0
for id in $(grep -o 'a([0-9]*)' src/shared/Config/Audio.luau | tr -dc '0-9\n'); do
  grep -q "asset/$id)" docs/AUDIO_ASSETS.md || { echo "  missing from docs/AUDIO_ASSETS.md: $id"; missing=1; }
done
[ "$missing" = 0 ] && echo "ok: $(grep -c 'a([0-9]*)' src/shared/Config/Audio.luau) IDs documented" || exit 1
