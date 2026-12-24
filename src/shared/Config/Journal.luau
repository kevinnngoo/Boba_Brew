--!strict
-- 0.7.0 customer journal. Familiarity grows by SERVING a guest successfully (by you or Bao).
-- Thresholds are low on purpose: with 11 everyday guests an average player meets someone new every
-- few minutes, makes a first friend in ~15–25 min and a first Regular in about an hour (economy sim).
return {
	Levels = {
		{ name = "New face", served = 0, icon = "👋" }, -- reached when you first meet them (portrait unlocks)
		{ name = "Friendly", served = 2, icon = "🙂", coins = 30 },
		{ name = "Regular", served = 5, icon = "💛", gift = true }, -- their personal gift (Config/Customers gift)
		{ name = "Best friends", served = 10, icon = "💖", coins = 100, title = true, photo = true },
	},
	-- Regulars order their favourites more often and leave a small loyalty tip on happy drinks.
	Regular = { level = 3, favoriteWeight = 2, loyaltyTip = 2 },
	-- Rarity weights when picking the next guest (a "rare" VIP is ~1 in 30 once unlocked).
	Rarity = { common = 1, rare = 0.35 },
	GiftFallbackCoins = 60, -- if a furniture gift is already at the storage cap
}
