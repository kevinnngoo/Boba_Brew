-- Prints docs/RECIPE_CATALOG.md from the live config (run by scripts/test.sh, so it never drifts).
local Recipes = require("src/shared/Config/Recipes")
local Ingredients = require("src/shared/Config/Ingredients")
local Economy = require("src/shared/Config/Economy")

local function name(id)
	local i = Ingredients.ById[id]
	return i.icon .. " " .. i.name
end

local out = {}
local function p(s)
	table.insert(out, s)
end
p("# Recipe Catalog")
p("")
p("_Generated from `src/shared/Config/Recipes.luau` and `Ingredients.luau` by `tools/gen_recipe_catalog.luau`. Do not edit by hand._")
p("")
p("Every drink is built cup → tea (steep minigame) → milk/flavors → toppings → ice & sweetness → shake → seal → serve.")
p("Coins shown are the base price at 2 stars; 3 stars pay ×" .. Economy.StarMultiplier[3] .. ", 1 star ×" .. Economy.StarMultiplier[1] .. ".")
p("Signature recipes are secret: they are discovered by sealing the right combination at your own shop (no purchase, no randomness).")
p("")
for _, tier in Recipes.Tiers do
	local col = Economy.Collections[tier.id]
	p("## " .. tier.icon .. " " .. tier.name .. (if col then "  (serve all → title \"" .. col.title .. "\" + " .. col.reward .. " coins)" else ""))
	p("")
	p("| Recipe | Tea | Milk & flavors | Toppings | Unlock | Coins |")
	p("|---|---|---|---|---|---|")
	for _, r in Recipes.List do
		if r.tier == tier.id then
			local adds, tops = {}, {}
			for _, a in r.addins do table.insert(adds, name(a)) end
			for _, t in r.toppings do table.insert(tops, name(t)) end
			local unlock = if r.hidden then "Lv " .. r.unlockLevel .. ", discover (+" .. (r.discoveryReward or 0) .. ")"
				elseif r.unlockCost == 0 then "Lv " .. r.unlockLevel .. ", free"
				else "Lv " .. r.unlockLevel .. ", " .. r.unlockCost .. " coins"
			p(string.format("| **%s** | %s | %s | %s | %s | %d |", r.name, if r.tea then name(r.tea) else "—",
				if #adds > 0 then table.concat(adds, ", ") else "—", if #tops > 0 then table.concat(tops, ", ") else "—", unlock, r.baseReward))
		end
	end
	p("")
end
p("## Ingredients")
p("")
p("| Ingredient | Kind | Unlocks at |")
p("|---|---|---|")
for _, i in Ingredients.List do
	if i.category ~= "cup" then
		p(string.format("| %s %s | %s | Lv %d |", i.icon, i.name, i.category, i.unlockLevel))
	end
end
p("")
p("## Mastery (per recipe)")
p("")
p("| Tier | Accepted serves | Bonus on that drink | One-time reward |")
p("|---|---|---|---|")
for _, m in Economy.Mastery do
	p(string.format("| %s %s | %d | +%d%% coins | %d coins |", m.icon, m.name, m.made, math.floor(m.bonus * 100 + 0.5), m.reward))
end
print(table.concat(out, "\n"))
