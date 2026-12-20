--!strict
-- Pure café-decorating rules: grid snapping, rotated footprints, and whether a placement is
-- allowed (inside a zone, off customer paths/seats/doors, no overlaps, owned copies left).
-- Used by the server (authoritative) and by the client preview (green/red ghost).
-- `F` = Config/Furniture, `L` = Config/CafeLayout. No Roblox APIs.
local FurnitureLogic = {}

export type Placed = { id: string, x: number, z: number, r: number }
export type Rect = { x0: number, z0: number, x1: number, z1: number }

-- Footprint in studs after rotation r (0..3 quarter turns).
function FurnitureLogic.size(F: any, item: any, r: number): (number, number)
	local w, d = item.w * F.Cell, item.d * F.Cell
	if r % 2 == 1 then
		return d, w
	end
	return w, d
end

-- Snap a centre so the footprint's edges land on grid lines.
function FurnitureLogic.snap(F: any, item: any, r: number, x: number, z: number): (number, number)
	local w, d = FurnitureLogic.size(F, item, r)
	local c = F.Cell
	local function s(v: number, span: number): number
		local half = span / 2
		return math.floor((v - half) / c + 0.5) * c + half
	end
	return s(x, w), s(z, d)
end

function FurnitureLogic.rect(F: any, item: any, p: Placed): Rect
	local w, d = FurnitureLogic.size(F, item, p.r)
	return { x0 = p.x - w / 2, z0 = p.z - d / 2, x1 = p.x + w / 2, z1 = p.z + d / 2 }
end

local EPS = 1e-6
local function overlaps(a: Rect, b: Rect): boolean
	return a.x0 < b.x1 - EPS and b.x0 < a.x1 - EPS and a.z0 < b.z1 - EPS and b.z0 < a.z1 - EPS
end
local function inside(a: Rect, z: Rect): boolean
	return a.x0 >= z.x0 - EPS and a.x1 <= z.x1 + EPS and a.z0 >= z.z0 - EPS and a.z1 <= z.z1 + EPS
end
FurnitureLogic._overlaps = overlaps

-- Shortest distance from a segment to a rectangle (0 if they touch).
local function segRectDist(ax: number, az: number, bx: number, bz: number, r: Rect): number
	local best = math.huge
	local steps = math.max(1, math.ceil(math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) / 0.25))
	for i = 0, steps do
		local t = i / steps
		local px, pz = ax + (bx - ax) * t, az + (bz - az) * t
		local dx = math.max(r.x0 - px, 0, px - r.x1)
		local dz = math.max(r.z0 - pz, 0, pz - r.z1)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
		if best == 0 then
			return 0
		end
	end
	return best
end
FurnitureLogic._segRectDist = segRectDist

function FurnitureLogic.zoneFor(L: any, rect: Rect): any?
	for _, z in L.Zones do
		if inside(rect, z) then
			return z
		end
	end
	return nil
end

-- Floor height for an item centred at (x, z) in `zone`.
function FurnitureLogic.floorY(L: any, zone: any, x: number, z: number, tier: number): number
	local p = L.Patio
	if tier >= 2 and zone.id == "yard" and x >= p.x0 and x <= p.x1 and z >= p.z0 and z <= p.z1 then
		return p.y
	end
	return zone.y
end

-- Can `p` be placed, given what is already placed? `skip` = index of the item being moved.
-- Returns ok, reason ("zone" | "blocked" | "path" | "overlap" | "unknown" | "bad").
function FurnitureLogic.canPlace(F: any, L: any, placed: { Placed }, p: Placed, skip: number?): (boolean, string?)
	local item = F.ById[p.id]
	if not item then
		return false, "unknown"
	end
	if typeof(p.x) ~= "number" or typeof(p.z) ~= "number" or p.x ~= p.x or p.z ~= p.z or typeof(p.r) ~= "number" or p.r % 1 ~= 0 or p.r < 0 or p.r > 3 then
		return false, "bad"
	end
	local sx, sz = FurnitureLogic.snap(F, item, p.r, p.x, p.z)
	if math.abs(sx - p.x) > EPS or math.abs(sz - p.z) > EPS then
		return false, "bad" -- the client always sends snapped positions
	end
	local rect = FurnitureLogic.rect(F, item, p)
	if not FurnitureLogic.zoneFor(L, rect) then
		return false, "zone"
	end
	local rug = item.layer == "rug"
	if not rug then
		for _, b in L.Blocked do
			if overlaps(rect, b) then
				return false, "blocked"
			end
		end
		for _, seg in L.Paths do
			if segRectDist(seg[1], seg[2], seg[3], seg[4], rect) < L.PathRadius then
				return false, "path"
			end
		end
	end
	for i, o in placed do
		if i ~= skip then
			local oi = F.ById[o.id]
			if oi and (oi.layer == "rug") == rug and overlaps(rect, FurnitureLogic.rect(F, oi, o)) then
				return false, "overlap"
			end
		end
	end
	return true, nil
end

-- How many copies of `id` are in storage (owned and not placed).
function FurnitureLogic.inStorage(owned: { [string]: number }, placed: { Placed }, id: string): number
	local n = owned[id] or 0
	for _, p in placed do
		if p.id == id then
			n -= 1
		end
	end
	return math.max(0, n)
end

-- Clean saved furniture: drop unknown items and invalid/overlapping placements, cap counts.
function FurnitureLogic.sanitize(F: any, L: any, fur: any): { owned: { [string]: number }, placed: { Placed } }
	local out = { owned = {}, placed = {} }
	if typeof(fur) ~= "table" then
		return out
	end
	if typeof(fur.owned) == "table" then
		for id, n in fur.owned do
			if F.ById[id] and typeof(n) == "number" and n == n then
				local c = math.clamp(math.floor(n), 0, F.MaxOwnedEach)
				if c > 0 then
					out.owned[id] = c
				end
			end
		end
	end
	if typeof(fur.placed) == "table" then
		for _, p in fur.placed do
			if #out.placed >= F.MaxPlaced then
				break
			end
			if typeof(p) == "table" and typeof(p.id) == "string" then
				local q = { id = p.id, x = p.x, z = p.z, r = p.r }
				if FurnitureLogic.inStorage(out.owned, out.placed, q.id) > 0 and FurnitureLogic.canPlace(F, L, out.placed, q) then
					table.insert(out.placed, q)
				end
			end
		end
	end
	return out
end

-- Café name: trims, collapses spaces, allows letters/digits/space and ' & - ! . only.
-- Returns the cleaned name or nil + reason. (Roblox text filtering happens on the server after.)
function FurnitureLogic.cleanName(F: any, raw: any): (string?, string?)
	if typeof(raw) ~= "string" then
		return nil, "bad"
	end
	local s = raw:gsub("[%c]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	if s:find("[^%w '&%-!%.]") then
		return nil, "chars"
	end
	if #s < F.Name.min then
		return nil, "short"
	elseif #s > F.Name.max then
		return nil, "long"
	end
	return s, nil
end

return FurnitureLogic
