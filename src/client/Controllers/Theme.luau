--!strict
-- Pastel UI kit: consistent panels, buttons and labels. Large touch targets (>= 48px).
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local Util = require(Shared.Util)

local Theme = {}
Theme.C = function(name: string): Color3
	return Util.color((Palette :: any)[name] or name)
end
Theme.Heading = Enum.Font.FredokaOne
Theme.Body = Enum.Font.GothamMedium
Theme.Bold = Enum.Font.GothamBold
Theme.onClick = nil :: (() -> ())? -- set by AudioController for click sounds
Theme.reducedMotion = false

function Theme.corner(parent: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 16)
	c.Parent = parent
end

function Theme.stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.C("BrownSugar")
	s.Thickness = thickness or 2
	s.Transparency = 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Theme.pad(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
end

function Theme.list(parent: Instance, horizontal: boolean?, padding: number?, align: Enum.HorizontalAlignment?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, padding or 8)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = align or Enum.HorizontalAlignment.Left
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Parent = parent
	return l
end

function Theme.panel(props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Theme.C("CreamLight")
	f.BorderSizePixel = 0
	Theme.corner(f, 20)
	Theme.stroke(f, Theme.C("BrownSugar"), 3)
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	return f
end

function Theme.label(text: string, size: number, font: Enum.Font?, color: Color3?, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.Font = font or Theme.Body
	l.TextColor3 = color or Theme.C("Ink")
	l.TextWrapped = true
	l.Size = UDim2.new(1, 0, 0, size + 8)
	l.TextXAlignment = Enum.TextXAlignment.Left
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	return l
end

-- Rounded pastel button with a squish animation. Returns the TextButton.
function Theme.button(text: string, colorName: string, onClick: (() -> ())?, props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundColor3 = Theme.C(colorName)
	b.Text = text
	b.Font = Theme.Heading
	b.TextSize = 20
	b.TextColor3 = Theme.C("Ink")
	b.TextWrapped = true
	b.Size = UDim2.fromOffset(140, 52)
	Theme.corner(b, 14)
	Theme.stroke(b, Theme.C("BrownSugar"), 2)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.93 }):Play()
	end)
	local function release()
		TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	b.MouseButton1Up:Connect(release)
	b.MouseLeave:Connect(release)
	if onClick then
		b.Activated:Connect(function()
			if Theme.onClick then
				Theme.onClick()
			end
			onClick()
		end)
	end
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	return b
end

-- Small corner badge, e.g. "Order" on the ingredient the customer wants.
function Theme.badge(parent: GuiObject, text: string, colorName: string, width: number?)
	local l = Instance.new("TextLabel")
	l.Name = "Badge"
	l.AnchorPoint = Vector2.new(1, 0)
	l.Position = UDim2.new(1, 4, 0, -8)
	l.Size = UDim2.fromOffset(width or 58, 20)
	l.BackgroundColor3 = Theme.C(colorName)
	l.Text = text
	l.Font = Theme.Bold
	l.TextSize = 12
	l.TextColor3 = Theme.C("Ink")
	l.ZIndex = (parent.ZIndex or 1) + 2
	Theme.corner(l, 10)
	Theme.stroke(l, Theme.C("BrownSugar"), 1.5)
	l.Parent = parent
end

function Theme.pop(obj: GuiObject)
	if Theme.reducedMotion then
		return
	end
	local s = obj:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	s.Parent = obj
	s.Scale = 0.85
	TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

return Theme
