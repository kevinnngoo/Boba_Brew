--!strict
-- Feature flags. Monetization is OFF until product IDs are approved and configured (see docs/MONETIZATION.md).
return {
	Monetization = false,
	Analytics = true, -- uses AnalyticsService custom/funnel events; safe no-op if the API errors
	SecretRecipes = true,
	Garden = false, -- Phase 4
	RushHour = false, -- Phase 4
	Visiting = true, -- anyone can walk into any shop; only owners can use stations
	DebugCommands = false, -- Studio-only helpers; never enable in production
}
