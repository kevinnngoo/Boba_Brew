-- Run from repo root: tools/luau-runner/target/release/luau-runner tests/run_all.luau
local T = require("tests/TestKit")
for _, spec in { "tests/DrinkLogic.spec", "tests/ShopSession.spec", "tests/Misc.spec", "tests/Guide.spec", "tests/Progression.spec", "tests/Weather.spec", "tests/Furniture.spec", "tests/RecipeLab.spec", "tests/Employees.spec", "tests/Journal.spec", "tests/Events.spec", "tests/Cozy.spec", "tests/MenuCups.spec" } do
	require(spec)
end
print(string.format("\n%d passed, %d failed", T.passed, T.failed))
for _, f in T.failures do
	print("FAIL " .. f)
end
if T.failed > 0 then
	error("tests failed")
end
