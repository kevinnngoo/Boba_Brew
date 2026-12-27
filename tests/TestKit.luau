-- Tiny test framework for the Luau runner.
local T = { passed = 0, failed = 0, failures = {} }
local current = ""

function T.describe(name: string, fn: () -> ())
	current = name
	fn()
end

function T.it(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		T.passed += 1
	else
		T.failed += 1
		table.insert(T.failures, current .. " > " .. name .. "\n    " .. tostring(err))
	end
end

local function fmt(v)
	return if type(v) == "string" then string.format("%q", v) else tostring(v)
end

function T.eq(actual, expected, msg: string?)
	if actual ~= expected then
		error((msg or "") .. " expected " .. fmt(expected) .. ", got " .. fmt(actual), 2)
	end
end
function T.truthy(v, msg: string?)
	if not v then
		error((msg or "expected truthy") .. ", got " .. fmt(v), 2)
	end
end
function T.near(a: number, b: number, eps: number?, msg: string?)
	if math.abs(a - b) > (eps or 1e-6) then
		error((msg or "") .. " expected ~" .. b .. ", got " .. a, 2)
	end
end

function T.deps()
	return {
		Ingredients = require("src/shared/Config/Ingredients"),
		Recipes = require("src/shared/Config/Recipes"),
		Economy = require("src/shared/Config/Economy"),
		Themes = require("src/shared/Config/Themes"),
		Employees = require("src/shared/Config/Employees"),
		Menu = require("src/shared/Config/Menu"),
	}
end

return T
