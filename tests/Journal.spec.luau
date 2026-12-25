local T = require("tests/TestKit")
local DataSchema = require("src/shared/Logic/DataSchema")
local ShopSession = require("src/shared/Logic/ShopSession")
local Journal = require("src/shared/Logic/Journal")
local J = require("src/shared/Config/Journal")
local Customers = require("src/shared/Config/Customers")
local Recipes = require("src/shared/Config/Recipes")
local Furniture = require("src/shared/Config/Furniture")
local EconomyLogic = require("src/shared/Logic/EconomyLogic")
local Economy = require("src/shared/Config/Economy")
local deps = { Furniture = Furniture, Recipes = Recipes }

local function find(id)
	return Journal.find(Customers, id)
end

T.describe("Customer catalog (0.7.0)", function()
	T.it("12 original guests with journal fields, one rare VIP", function()
		T.eq(#Customers, 12)
		local seen, vips = {}, 0
		for _, c in Customers do
			T.truthy(not seen[c.id], "duplicate id " .. c.id)
			seen[c.id] = true
			T.truthy(c.archetype and c.bio and c.usual and c.gift and c.title, c.id .. " has journal fields")
			T.truthy(#c.usual >= 1, c.id .. " has Regular greetings")
			for _, f in c.favorites do
				T.truthy(Recipes.ById[f], c.id .. " favourite " .. f)
			end
			if c.gift.furniture then
				T.truthy(Furniture.ById[c.gift.furniture], c.id .. " gift furniture exists")
			elseif c.gift.hint then
				T.truthy(Recipes.ById[c.gift.hint] and Recipes.ById[c.gift.hint].hidden, c.id .. " hint is a secret recipe")
			end
			if c.rarity == "rare" then
				vips += 1
			end
		end
		T.eq(vips, 1)
	end)
end)

T.describe("Journal familiarity", function()
	T.it("meeting unlocks the portrait (level 1, no coins); serving climbs levels once", function()
		local data = DataSchema.migrate(nil)
		local ups = Journal.meet(Customers, J, deps, data, "grandma")
		T.eq(#ups, 1)
		T.eq(ups[1].level, 1)
		T.eq(data.coins, 0)
		T.eq(#Journal.meet(Customers, J, deps, data, "grandma"), 0, "second meeting: no level-up")
		T.eq(data.journal.grandma.met, 2)
		local L = J.Levels
		for _ = 1, L[2].served - 1 do
			T.eq(#Journal.serve(Customers, J, deps, data, "grandma"), 0)
		end
		local two = Journal.serve(Customers, J, deps, data, "grandma")
		T.eq(#two, 1)
		T.eq(two[1].levelName, "Friendly")
		T.eq(data.coins, L[2].coins)
		for _ = L[2].served + 1, L[3].served - 1 do
			Journal.serve(Customers, J, deps, data, "grandma")
		end
		local five = Journal.serve(Customers, J, deps, data, "grandma")
		T.eq(five[1].level, 3)
		T.eq(five[1].furniture, "paper_lantern")
		T.eq(data.furniture.owned.paper_lantern, 1)
		T.truthy(Journal.isRegular(J, data, "grandma"))
		for _ = L[3].served + 1, L[4].served - 1 do
			T.eq(#Journal.serve(Customers, J, deps, data, "grandma"), 0)
		end
		local ten = Journal.serve(Customers, J, deps, data, "grandma")
		T.eq(ten[1].level, 4)
		T.truthy(data.titles[find("grandma").title])
		T.truthy(data.photos.grandma)
		local total = L[2].coins + L[4].coins
		T.eq(data.coins, total)
		for _ = 1, 20 do
			T.eq(#Journal.serve(Customers, J, deps, data, "grandma"), 0, "no rewards past max")
		end
		T.eq(data.coins, total, "no duplicate coins")
		T.eq(data.furniture.owned.paper_lantern, 1, "no duplicate gift")
	end)

	T.it("hint gifts mark the secret recipe; gifts at the storage cap become coins", function()
		local data = DataSchema.migrate(nil)
		data.journal.matcha_lover = { met = 1, served = J.Levels[3].served - 1, level = 2 }
		local ups = Journal.serve(Customers, J, deps, data, "matcha_lover")
		T.eq(ups[1].hint, "moonlight_matcha")
		T.truthy(data.hints.moonlight_matcha)
		local d2 = DataSchema.migrate(nil)
		d2.furniture.owned.paper_lantern = Furniture.MaxOwnedEach
		d2.journal.grandma = { met = 1, served = J.Levels[3].served - 1, level = 2 }
		local u2 = Journal.serve(Customers, J, deps, d2, "grandma")
		T.eq(u2[1].furniture, nil)
		T.eq(d2.coins, J.GiftFallbackCoins)
		T.eq(d2.furniture.owned.paper_lantern, Furniture.MaxOwnedEach)
	end)

	T.it("unknown customers and bad ids are ignored", function()
		local data = DataSchema.migrate(nil)
		T.eq(#Journal.meet(Customers, J, deps, data, "nobody"), 0)
		T.eq(#Journal.serve(Customers, J, deps, data, 42), 0)
		T.eq(next(data.journal), nil)
	end)

	T.it("an old save mid-visit (served without a meeting) still counts as met", function()
		local data = DataSchema.migrate(nil)
		local ups = Journal.serve(Customers, J, deps, data, "neighbor")
		T.eq(ups[1].level, 1)
		T.eq(data.journal.neighbor.met, 1)
	end)

	T.it("sanitize keeps journal shape and drops junk", function()
		local data = DataSchema.migrate(nil)
		data.journal = { grandma = { met = -3, served = 2.7, level = 99 }, [5] = {}, bad = "x" }
		data.hints = { strawberry_cloud = true, x = 1 }
		data.titles = "nope"
		DataSchema.sanitize(data)
		T.eq(data.journal.grandma.met, 0)
		T.eq(data.journal.grandma.served, 2)
		T.eq(data.journal.grandma.level, #J.Levels)
		T.eq(data.journal.bad, nil)
		T.eq(data.hints.x, nil)
		T.truthy(data.hints.strawberry_cloud)
		T.eq(typeof(data.titles), "table")
		local fresh = DataSchema.migrate(nil)
		T.eq(typeof(fresh.journal), "table")
		T.eq(typeof(fresh.photos), "table")
	end)

	T.it("next-reward text names each step and stops at best friends", function()
		local c = find("grandma")
		T.truthy(Journal.nextReward(J, deps, c, 0):find("Meet"))
		T.truthy(Journal.nextReward(J, deps, c, 1):find(tostring(J.Levels[2].coins)))
		T.truthy(Journal.nextReward(J, deps, c, 2):find("Paper Lantern") or Journal.nextReward(J, deps, c, 2):find("gift"))
		T.truthy(Journal.nextReward(J, deps, c, 3):find(c.title, 1, true))
		T.eq(Journal.nextReward(J, deps, c, 4), nil)
	end)
end)

T.describe("Regulars and VIP", function()
	T.it("regulars ask for favourites more often and tip on happy drinks", function()
		local data = DataSchema.migrate(nil)
		local c = find("strawberry_fan")
		T.eq(#Journal.favorites(J, data, c), #c.favorites)
		T.eq(Journal.mods(J, data, c).guestTip, 0)
		data.journal[c.id] = { met = 5, served = 5, level = 3 }
		T.eq(#Journal.favorites(J, data, c), #c.favorites * (1 + J.Regular.favoriteWeight))
		T.eq(Journal.mods(J, data, c).guestTip, J.Regular.loyaltyTip)
		local m = Journal.mods(J, data, find("duchess_dot"))
		T.truthy(m.guestBonus > 0)
		T.eq(Journal.mods(J, data, nil).guestBonus, 0)
	end)

	T.it("VIP is level-gated and rare; never picks a guest already present", function()
		local seq = 0
		local function rnd()
			seq = (seq * 1103515245 + 12345) % 2147483648
			return seq / 2147483648
		end
		local vip = 0
		for _ = 1, 3000 do
			if Journal.pick(Customers, J, {}, 1, rnd).rarity == "rare" then
				vip += 1
			end
		end
		T.eq(vip, 0, "no VIP before Lv4")
		for _ = 1, 3000 do
			if Journal.pick(Customers, J, {}, 6, rnd).rarity == "rare" then
				vip += 1
			end
		end
		local rate = vip / 3000
		T.truthy(rate > 0.01 and rate < 0.06, "VIP rate ~1/30, got " .. rate)
		local present = {}
		for _, c in Customers do
			present[c.id] = true
		end
		present.grandma = nil
		for _ = 1, 50 do
			T.eq(Journal.pick(Customers, J, present, 6, rnd).id, "grandma")
		end
		T.truthy(Journal.pick(Customers, J, { grandma = true, neighbor = true }, 1, rnd).id ~= "grandma")
	end)

	T.it("VIP bonus, loyalty tip and event bonus are added to serve coins", function()
		local r = Recipes.ById.classic_milk_tea
		local base = EconomyLogic.drinkReward(Economy, r, 3, false, {}, false, {})
		local more = EconomyLogic.drinkReward(Economy, r, 3, false, {}, false, { guestBonus = 0.5, guestTip = 2, eventBonus = 0.2 })
		T.truthy(more.guest > 0 and more.event > 0)
		T.eq(more.coins, base.coins + more.guest + more.event + 2)
		local oneStar = EconomyLogic.drinkReward(Economy, r, 1, false, {}, false, { guestTip = 2 })
		T.eq(oneStar.tip, EconomyLogic.drinkReward(Economy, r, 1, false, {}, false, {}).tip, "no loyalty tip on 1-star")
	end)
end)
