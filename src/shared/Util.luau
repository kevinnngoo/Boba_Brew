--!strict
local Util = {}

local cache: { [string]: Color3 } = {}
function Util.color(hex: string): Color3
	local c = cache[hex]
	if not c then
		c = Color3.fromHex(hex)
		cache[hex] = c
	end
	return c
end

-- Create an Instance with properties in one call.
function Util.make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in props do
			if k == "Parent" then
				parent = v
			else
				(inst :: any)[k] = v
			end
		end
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

return Util
