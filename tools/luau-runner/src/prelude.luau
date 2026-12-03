-- Test-runner prelude: emulates Roblox `script` instances as path proxies so modules can use
-- require(script.Parent.Foo) unchanged. Paths are relative to the repo root.
local cache = {}
local function proxy(path: string)
	return setmetatable({ __path = path }, {
		__index = function(_, k)
			if k == "Parent" then
				return proxy(string.match(path, "^(.*)/[^/]+$") or ".")
			end
			return proxy(path .. "/" .. k)
		end,
	})
end
local function resolve(path)
	for _, cand in { path .. ".luau", path .. "/init.luau", path .. ".lua" } do
		local s = __read(cand)
		if s then
			return s, cand
		end
	end
	return nil, nil
end
function require(target)
	local path = if type(target) == "table" then rawget(target, "__path") else target
	if cache[path] ~= nil then
		return cache[path]
	end
	local src, file = resolve(path)
	assert(src, "module not found: " .. tostring(path))
	local env = setmetatable({ script = proxy(path) }, { __index = _G })
	local result = __load(src, file, env)()
	cache[path] = result
	return result
end
