local function format(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local expect = {}

function expect.equal(actual: any, expected: any)
	if actual ~= expected then
		error(string.format("expected %s, got %s", format(expected), format(actual)), 2)
	end
end

function expect.near(actual: number, expected: number, tolerance: number?)
	local limit = tolerance or 1e-6
	if type(actual) ~= "number" or math.abs(actual - expected) > limit then
		error(string.format("expected %s within %s of %s", format(actual), format(limit), format(expected)), 2)
	end
end

function expect.truthy(value: any)
	if not value then
		error(string.format("expected truthy, got %s", format(value)), 2)
	end
end

function expect.falsy(value: any)
	if value then
		error(string.format("expected falsy, got %s", format(value)), 2)
	end
end

function expect.throws(callback: () -> ()): string
	local ok, problem = pcall(callback)
	if ok then
		error("expected the function to throw", 2)
	end
	return tostring(problem)
end

local function runOne(callback: () -> (), timeout: number): (string, string?)
	local done, ok, problem = false, false, nil
	task.spawn(function()
		ok, problem = pcall(callback)
		done = true
	end)
	local waited = 0
	while not done and waited < timeout do
		waited += task.wait()
	end
	if not done then
		return "TIMEOUT", string.format("exceeded %.1fs", timeout)
	end
	return if ok then "PASS" else "FAIL", if ok then nil else tostring(problem)
end

local function wanted(name: string, client: boolean): boolean
	if not string.match(name, "%.spec$") then
		return false
	end
	local clientOnly = string.match(name, "%.client%.spec$") ~= nil
	return clientOnly == client
end

return function(root: Instance, filter: string?, timeout: number?)
	local totals = { run = 0, passed = 0, failed = 0, failures = {} }
	local client = game:GetService("RunService"):IsClient()
	for _, module in script.Parent:GetChildren() do
		if module:IsA("ModuleScript") and wanted(module.Name, client) and (filter == nil or string.find(module.Name, filter, 1, true)) then
			local loaded, suite = pcall(require, module)
			if not loaded or type(suite) ~= "function" then
				totals.run += 1
				totals.failed += 1
				table.insert(totals.failures, module.Name .. ": " .. tostring(suite))
				continue
			end
			local t = { expect = expect }
			function t.test(name: string, callback: () -> ())
				totals.run += 1
				local status, message = runOne(callback, timeout or 5)
				if status == "PASS" then
					totals.passed += 1
				else
					totals.failed += 1
					local line = string.format("[%s] %s > %s | %s", status, module.Name, name, tostring(message))
					table.insert(totals.failures, line)
					warn(line)
				end
			end
			local built, problem = pcall(suite, t, root)
			if not built then
				totals.run += 1
				totals.failed += 1
				table.insert(totals.failures, module.Name .. ": " .. tostring(problem))
			end
		end
	end
	print(string.format("[AnojFX tests, %s] %d run, %d passed, %d failed", if client then "client" else "server", totals.run, totals.passed, totals.failed))
	return totals
end
