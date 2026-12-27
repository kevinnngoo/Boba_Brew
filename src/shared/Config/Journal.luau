--!strict
-- 0.7.0 customer journal. Familiarity grows by SERVING a guest successfully (by you or Bao).
-- Tuned with the economy sim (docs/ECONOMY_VALIDATION.md): an average player meets a new guest every
-- few minutes, makes a first friend in ~10 min, a first Regular in ~40 min and their first Best Friend
-- after a few sessions, so the journal stays a long-term goal without grinding any single guest.
return {
	Levels = {
		{ name = "New face", served = 0, icon = "👋" }, -- reached when you first meet them (portrait unlocks)
		{ name = "Friendly", served = 3, icon = "🙂", coins = 25 },
		{ name = "Regular", served = 8, icon = "💛", gift = true }, -- their personal gift (Config/Customers gift)
		{ name = "Best friends", served = 20, icon = "💖", coins = 80, title = true, photo = true, cup = true }, -- cup: their cup design, if they have one (Config/Cups `from`)
	},
	-- Regulars order their favourites more often and leave a small loyalty tip on happy drinks.
	Regular = { level = 3, favoriteWeight = 2, loyaltyTip = 2 },
	-- Rarity weights when picking the next guest (a "rare" VIP is ~1 in 30 once unlocked).
	Rarity = { common = 1, rare = 0.35 },
	GiftFallbackCoins = 60, -- if a furniture gift is already at the storage cap
}
