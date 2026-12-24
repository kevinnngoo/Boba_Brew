-- Headless HUD LAYOUT check across real device sizes. Measures where each top-level HUD
-- element lands (design px) and asserts: no overlaps between elements, nothing under the
-- Roblox chat window / mobile thumbstick / jump button, nothing off-screen.
-- Text heights are estimated conservatively (wide glyphs, byte-length for emoji).
local Mock = require("tests/smoke/RobloxMock")
local sharedProxy = setmetatable({ __path = "src/shared" }, {
	__index = function(_, k)
		local function px(path)
			return setmetatable({ __path = path }, { __index = function(_, kk) return px(path .. "/" .. kk) end })
		end
		return px("src/shared/" .. k)
	end,
})
Mock.install(sharedProxy)

local Store = require("src/client/Controllers/Store")
local HUD = require("src/client/Controllers/HUD")
local StationPanel = require("src/client/Controllers/StationPanel")
require("src/client/Controllers/AudioController").init()

local function state(order, drink, tutorial)
	return {
		coins = 12345, xp = 70, level = 12, levelInto = 10, levelNeed = 120, reputation = 999,
		order = order, drink = drink, recipes = {}, upgrades = {}, shopTier = 1, theme = "classic", ownedCosmetics = {},
		tutorial = tutorial, settings = { music = 0.6, sfx = 0.8, reducedMotion = false }, stats = { served = 1 }, plotId = 1, memoryOnly = false,
	}
end
-- Worst case: the longest recipe, half made, with a wrong extra, and the tutorial coach showing.
local bigOrder = { id = 1, recipeId = "rainbow_pearl_tea", cup = "cup_large", ice = "less", sweet = "half", customer = "Grandma Lin" }
local halfDrink = { cup = "cup_large", tea = "jasmine_tea", addins = { "strawberry", "milk" }, toppings = { "strawberry_pearls" } }
Store.state = state(bigOrder, halfDrink, { done = false, step = 1 })

local root = HUD.init()
StationPanel.init(root, HUD.toast)
require("src/client/Controllers/DecorMode").init(root, HUD.toast)
for _, m in { { "📖", "Recipes" }, { "🛠", "Upgrades" }, { "🎨", "Decorate" }, { "📔", "Journal" }, { "⚙", "Settings" } } do
	HUD.addMenuButton(m[1], m[2], "Cream", function() end)
end
Mock.runFor(1)
local gui = Mock.localPlayer.PlayerGui:FindFirstChild("BobaUI")

-- ---------------------------------------------------------------- measuring
local function scaleOf(obj)
	local u = obj:FindFirstChildOfClass("UIScale")
	return if u then u.Scale else 1
end
local function num(u, len) return u.Scale * len + u.Offset end
local function pads(obj)
	local p = obj:FindFirstChildOfClass("UIPadding")
	if not p then return 0, 0, 0, 0 end
	local function o(u) return if u and type(u) == "table" and u.Offset then u.Offset else 0 end
	return o(p.PaddingTop), o(p.PaddingBottom), o(p.PaddingLeft), o(p.PaddingRight)
end
local function textHeight(label, width)
	local size = label.TextSize
	local lines = 0
	for line in string.gmatch(label.Text .. "\n", "(.-)\n") do
		lines += math.max(1, math.ceil(#line * size * 0.55 / math.max(width, 1)))
	end
	return lines * size * 1.25
end
local height
local function visibleKids(obj)
	local out = {}
	for _, c in obj:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then table.insert(out, c) end
	end
	return out
end
function height(obj, parentH, width)
	if obj.AutomaticSize.Name == "None" or obj.AutomaticSize.Name == "X" then
		return num(obj.Size.Y, parentH)
	end
	local pt, pb, pl, pr = pads(obj)
	local inner = width - pl - pr
	if obj.ClassName == "TextLabel" then
		return math.max(obj.Size.Y.Offset, textHeight(obj, inner) + pt + pb)
	end
	local list = obj:FindFirstChildOfClass("UIListLayout")
	local kids = visibleKids(obj)
	local sum = 0
	for _, k in kids do
		sum += height(k, 0, num(k.Size.X, inner))
	end
	if list and #kids > 1 then sum += list.Padding.Offset * (#kids - 1) end
	return math.max(obj.Size.Y.Offset, sum + pt + pb)
end
-- Rect of a row container (horizontal UIListLayout): the actual extent of its children.
local function rowRect(frame, W, H)
	local fw, fh = num(frame.Size.X, W), num(frame.Size.Y, H)
	local fx = num(frame.Position.X, W) - frame.AnchorPoint.X * fw
	local fy = num(frame.Position.Y, H) - frame.AnchorPoint.Y * fh
	local list = frame:FindFirstChildOfClass("UIListLayout")
	local kids = visibleKids(frame)
	local cw, ch = 0, 0
	for _, k in kids do
		cw += num(k.Size.X, fw); ch = math.max(ch, num(k.Size.Y, fh))
	end
	cw += list.Padding.Offset * math.max(0, #kids - 1)
	local k = scaleOf(frame)
	-- UIScale shrinks around the anchor point.
	local ax, ay = fx + frame.AnchorPoint.X * fw, fy + frame.AnchorPoint.Y * fh
	fw, fh, cw, ch = fw * k, fh * k, cw * k, ch * k
	fx, fy = ax - frame.AnchorPoint.X * fw, ay - frame.AnchorPoint.Y * fh
	local align = list.HorizontalAlignment.Name
	local x = if align == "Right" then fx + fw - cw elseif align == "Center" then fx + (fw - cw) / 2 else fx
	return { x = x, y = fy, w = cw, h = ch }
end
local function rect(obj, W, H)
	local k = scaleOf(obj)
	local w = num(obj.Size.X, W)
	local h = height(obj, H, w)
	w, h = w * k, h * k
	return { x = num(obj.Position.X, W) - obj.AnchorPoint.X * w, y = num(obj.Position.Y, H) - obj.AnchorPoint.Y * h, w = w, h = h }
end
local function overlap(a, b)
	return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end
local function fmt(r) return string.format("(%.0f,%.0f %.0fx%.0f)", r.x, r.y, r.w, r.h) end

-- ---------------------------------------------------------------- devices
local devices = {
	{ "iPhone SE (667x375)", 667, 375, 0, true },
	{ "Android small (740x360)", 740, 360, 0, true },
	{ "iPhone 14 (844x390)", 844, 390, 47, true },
	{ "iPhone 14 Pro Max (932x430)", 932, 430, 47, true },
	{ "iPad mini (1133x744)", 1133, 744, 0, true },
	{ "iPad Pro 12.9 (1366x1024)", 1366, 1024, 0, true },
	{ "Laptop (1366x768)", 1366, 768, 0, false },
	{ "Desktop (1920x1080)", 1920, 1080, 0, false },
	{ "Small window (1024x600)", 1024, 600, 0, false },
}
local TOP_BAR = 58
VERBOSE = true
local problems, checks = 0, 0
local UIS = game:GetService("UserInputService")
local brewer = Instance.new("Part")
local char = Instance.new("Model")
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Parent = char
Mock.setInternal(Mock.localPlayer, "Character", char)

local fresh = state(nil, { addins = {}, toppings = {} }, { done = false, step = 0 })
fresh.stats = { served = 0 }
fresh.coins = 0
for pass = 1, 3 do
if pass == 3 then
	print("-- pass 3: brand-new player (welcome banner, coins + ⚙ only)")
end
if pass == 2 then
	Store.state = state(bigOrder, { cup = "cup_small", tea = "black_tea", addins = { "milk", "mango", "taro" }, toppings = { "tapioca", "lychee_jelly", "pudding" } }, { done = false, step = 1 })
	print("-- pass 2: wrong drink with many extras")
end
for _, d in devices do
	local name, vw, vh, side, touch = d[1], d[2], d[3], d[4], d[5]
	Mock.setInternal(workspace.CurrentCamera, "ViewportSize", Vector2.new(vw, vh))
	Mock.setInternal(gui, "AbsoluteSize", Vector2.new(vw - 2 * side, vh - TOP_BAR))
	Mock.setInternal(gui, "AbsolutePosition", Vector2.new(side, TOP_BAR))
	Mock.setInternal(UIS, "TouchEnabled", touch)
	-- "decor" = café decorating bar (not reachable by a brand-new player: no menu yet).
	for _, scenario in (if pass == 3 then { "hud", "station", "mixins" } else { "hud", "station", "mixins", "decor" }) do
		-- "station" = the compact Brewer sheet, "mixins" = a full-size station panel.
		if scenario == "station" then StationPanel.open("Brewer", brewer)
		elseif scenario == "mixins" then StationPanel.open("Mixins", brewer)
		else StationPanel.close() end
		local decorBar = root:FindFirstChild("DecorBar")
		if decorBar then decorBar.Visible = scenario == "decor" end
		HUD.setDecorOpen(scenario == "decor")
		HUD.setStationOpen(scenario == "station" or scenario == "mixins")
		HUD._layout()
		if pass == 3 then
			HUD._resetWelcome()
			Store._apply(fresh)
		else
			Store._apply(Store.state)
		end
		Mock.runFor(1)
		local W, H = HUD.designSize.X, HUD.designSize.Y
		local els = {}
		local function add(label, obj, r)
			if obj.Visible then table.insert(els, { label, r or rect(obj, W, H) }) end
		end
		add("stats", root:FindFirstChild("Stats"), rowRect(root:FindFirstChild("Stats"), W, H))
		add("orderCard", root:FindFirstChild("OrderCard"))
		add("coach", root:FindFirstChild("Coach"))
		local menu = root:FindFirstChild("MenuButtons")
		if menu.Visible then add("menu", menu, rowRect(menu, W, H)) end
		add("stationPanel", root:FindFirstChild("StationPanel"))
		add("welcome", root:FindFirstChild("Welcome"))
		if decorBar then add("decorBar", decorBar) end
		local issues = {}
		for i = 1, #els do
			local a = els[i]
			checks += 1
			if a[2].x < -0.5 or a[2].y < -0.5 or a[2].x + a[2].w > W + 0.5 or a[2].y + a[2].h > H + 0.5 then
				table.insert(issues, a[1] .. " off-screen " .. fmt(a[2]))
			end
			for j = i + 1, #els do
				checks += 1
				if overlap(a[2], els[j][2]) then
					table.insert(issues, a[1] .. " " .. fmt(a[2]) .. " overlaps " .. els[j][1] .. " " .. fmt(els[j][2]))
				end
			end
			-- Touch controls are hidden while a station panel is open, so zones only matter otherwise.
			if scenario == "hud" or scenario == "decor" or not touch then -- touch controls hide while a panel is open
				for zname, z in HUD.zones do
					checks += 1
					if overlap(a[2], z) then
						table.insert(issues, a[1] .. " " .. fmt(a[2]) .. " under " .. zname .. " " .. fmt(z))
					end
				end
			end
		end
		local seen = {}
		for _, e in els do table.insert(seen, e[1] .. fmt(e[2])) end
		if VERBOSE then print("      " .. table.concat(seen, " ")) end
		-- The worst case must actually be on screen, or the check proves nothing.
		if pass == 3 and scenario == "hud" and not root:FindFirstChild("Welcome").Visible then
			table.insert(issues, "welcome banner not visible for a brand-new player")
		end
		if pass < 3 and scenario == "hud" and (not root:FindFirstChild("Coach").Visible or not root:FindFirstChild("OrderCard").Visible) then
			table.insert(issues, "coach/order card not visible in the worst-case HUD state")
		end
		local tag = string.format("%-30s %-8s scale %.2f design %4.0fx%-4.0f", name, scenario, HUD.scale, W, H)
		if #issues == 0 then
			print("ok   " .. tag)
		else
			problems += #issues
			print("FAIL " .. tag)
			for _, i in issues do print("       " .. i) end
		end
	end
end
end
for _, e in Mock.errors do problems += 1; print("FAIL (in thread) " .. e) end
print(string.format("\nlayout: %d checks, %d problems", checks, problems))
if problems > 0 then error("layout problems") end
