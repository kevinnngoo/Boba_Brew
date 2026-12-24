--!strict
-- Where furniture may go in a shop, in plot-local studs (x across the shop, z toward the street;
-- the counter is at z≈7, stations along the back wall at z≈-10). Mirrors WorldService.buildShop
-- and CustomerService's walk lines; tests/Furniture.spec checks the two stay in agreement.
--
-- Zones: rectangles furniture must sit fully inside. Blocked: rectangles nothing solid may touch
-- (seats, tables, doorways). Paths: straight customer walk lines kept clear by PathRadius.
-- Rugs ignore Blocked/Paths (they are flat) but still stay inside a zone.
export type Rect = { x0: number, z0: number, x1: number, z1: number }

return {
	Zones = {
		{ id = "lounge", name = "Inside, by the window", x0 = -15, z0 = -4, x1 = -9, z1 = 4, y = 1 },
		{ id = "yard", name = "Front yard", x0 = -21, z0 = 12, x1 = 21, z1 = 30, y = 0 },
	},
	Blocked = {
		{ x0 = -16, z0 = 14.6, x1 = -8, z1 = 19.4, why = "seats" }, -- base tables + stools (±12, 17)
		{ x0 = 8, z0 = 14.6, x1 = 16, z1 = 19.4, why = "seats" },
		{ x0 = -20, z0 = 18, x1 = -16, z1 = 24, why = "tier 2 seats" }, -- patio tables (±18, 21)
		{ x0 = 16, z0 = 18, x1 = 20, z1 = 24, why = "tier 2 seats" },
		{ x0 = -14, z0 = 10, x1 = -8, z1 = 14, why = "side door" }, -- gaps beside the counter
		{ x0 = 8, z0 = 10, x1 = 14, z1 = 14, why = "side door" },
		{ x0 = -15, z0 = 3, x1 = -9, z1 = 4, why = "walkway to the side door" },
	},
	Paths = {
		{ 0, 10, 0, 30 }, -- queue line and approach to the counter
		{ -14, 40, 0, 24 }, -- arrive / leave (odd plots spawn customers at +14, even at -14)
		{ 14, 40, 0, 24 },
		{ 0, 24, -14.4, 17 }, { 0, 24, -9.6, 17 }, { 0, 24, 9.6, 17 }, { 0, 24, 14.4, 17 }, -- to seats
		{ 0, 24, -18, 18.8 }, { 0, 24, -18, 23.2 }, { 0, 24, 18, 18.8 }, { 0, 24, 18, 23.2 },
		-- 0.7.0 staff lane: the Server's post → behind the queue → the approach point. Kept clear like
		-- customer paths, so Theo's route (lane + the seat paths above) can never be blocked by furniture.
		{ -5, 12.8, -5, 26 }, { -5, 26, 0, 24 },
	},
	-- Waypoints (plot-local x, z) the Server walks through, all on Paths. See Logic/StaffRoute.
	StaffLane = { post = { -5, 12.8 }, corner = { -5, 26 }, hub = { 0, 24 } },
	PathRadius = 2,
	-- Tier-2 patio deck raises the yard floor inside this rect.
	Patio = { x0 = -22, z0 = 12, x1 = 22, z1 = 24, y = 0.5 },
}
