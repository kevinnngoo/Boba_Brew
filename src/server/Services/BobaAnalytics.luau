--!strict
-- Privacy-conscious analytics via Roblox AnalyticsService (aggregate, no personal data).
-- Every call is pcall-wrapped so analytics can never break gameplay.
local AnalyticsService = game:GetService("AnalyticsService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FeatureFlags = require(Shared.Config.FeatureFlags)

local BobaAnalytics = {}
local loggedSteps: { [Player]: { [number]: boolean } } = {}

function BobaAnalytics.Init() end
function BobaAnalytics.Start()
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		loggedSteps[p] = nil
	end)
end

-- Onboarding funnel: 1 Joined, 2 FirstOrder, 3 FirstCup, 4 FirstSeal, 5 FirstServe, 6 FirstPurchase, 7 TutorialComplete
function BobaAnalytics.funnel(player: Player, step: number, name: string)
	if not FeatureFlags.Analytics then
		return
	end
	local seen = loggedSteps[player] or {}
	loggedSteps[player] = seen
	if seen[step] then
		return
	end
	seen[step] = true
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function BobaAnalytics.event(player: Player, name: string, value: number?, fields: { [string]: string }?)
	if not FeatureFlags.Analytics then
		return
	end
	pcall(function()
		local custom = nil
		if fields then
			custom = {}
			local i = 1
			for _, v in fields do
				if i > 3 then
					break
				end
				custom[(Enum.AnalyticsCustomFieldKeys :: any)["CustomField0" .. i].Name] = v
				i += 1
			end
		end
		AnalyticsService:LogCustomEvent(player, name, value or 1, custom)
	end)
end

return BobaAnalytics
