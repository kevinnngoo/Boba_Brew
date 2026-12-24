--!strict
-- Staff walking routes as plot-local (x, z) waypoints. Pure. Every leg lies on a CafeLayout path
-- (furniture can't be placed within PathRadius of one), so a route can never be blocked by decor.
-- No pathfinding service calls: routes are a few precomputed straight legs.
local StaffRoute = {}

local function sub(a: { number }, b: { number }): (number, number)
	return a[1] - b[1], a[2] - b[2]
end

-- Where the Server stands to talk to a seated guest: on the seat's own path, `gap` studs short of it.
function StaffRoute.besideSeat(L: any, seat: { number }, gap: number?): { number }
	local hub = L.StaffLane.hub
	local dx, dz = sub(hub, seat)
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-6 then
		return { hub[1], hub[2] }
	end
	local g = math.min(gap or 2.4, len)
	return { seat[1] + dx / len * g, seat[2] + dz / len * g }
end

-- post → corner → hub → beside the seat. Reverse it to walk back.
function StaffRoute.toSeat(L: any, seat: { number }): { { number } }
	local lane = L.StaffLane
	return { lane.post, lane.corner, lane.hub, StaffRoute.besideSeat(L, seat) }
end

function StaffRoute.reverse(route: { { number } }): { { number } }
	local out = {}
	for i = #route, 1, -1 do
		table.insert(out, route[i])
	end
	return out
end

-- Distance from point p to segment ab (all {x, z}).
function StaffRoute.distToSegment(p: { number }, a: { number }, b: { number }): number
	local abx, abz = b[1] - a[1], b[2] - a[2]
	local apx, apz = p[1] - a[1], p[2] - a[2]
	local l2 = abx * abx + abz * abz
	local t = if l2 > 0 then math.clamp((apx * abx + apz * abz) / l2, 0, 1) else 0
	local cx, cz = a[1] + abx * t - p[1], a[2] + abz * t - p[2]
	return math.sqrt(cx * cx + cz * cz)
end

-- True when a straight leg a→b stays on one CafeLayout path (sampled every half stud).
function StaffRoute.legOnPaths(L: any, a: { number }, b: { number }): boolean
	local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	local steps = math.max(1, math.ceil(len / 0.5))
	for i = 0, steps do
		local t = i / steps
		local p = { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t }
		local ok = false
		for _, seg in L.Paths do
			if StaffRoute.distToSegment(p, { seg[1], seg[2] }, { seg[3], seg[4] }) <= 0.05 then
				ok = true
				break
			end
		end
		if not ok then
			return false
		end
	end
	return true
end

return StaffRoute
