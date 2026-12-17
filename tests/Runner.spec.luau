return function(t, root)
	local Runner = require(root.Runner)
	local Pool = require(root.Pool)
	local expect = t.expect

	local counter = 0
	local function define(options: { [string]: any }?)
		counter += 1
		local definition = {
			name = "RunnerTest" .. counter,
			play = function(fx)
				fx:linger(10)
			end,
		}
		for key, value in options or {} do
			definition[key] = value
		end
		return Runner.register(definition)
	end

	t.test("a cooldown blocks a second play for the same player", function()
		local definition = define({ cooldown = 10 })
		expect.truthy(Runner.ready(definition, nil))
		expect.falsy(Runner.ready(definition, nil))
	end)

	t.test("no cooldown never blocks", function()
		local definition = define()
		expect.truthy(Runner.ready(definition, nil))
		expect.truthy(Runner.ready(definition, nil))
	end)

	t.test("the active count goes up on run and down on stop", function()
		local definition = define()
		local before = Runner.count
		local handle = Runner.run(definition, nil, {}, true)
		expect.equal(Runner.count, before + 1)
		handle:stop()
		handle:stop()
		expect.equal(Runner.count, before)
	end)

	t.test("when full, an effect from another player is skipped", function()
		local definition = define()
		local maximum = Runner.maxActive
		Runner.maxActive = Runner.count + 1
		local kept = Runner.run(definition, nil, {}, true)
		local skipped = Runner.run(definition, nil, {}, false)
		expect.truthy(kept)
		expect.equal(skipped, nil)
		kept:stop()
		Runner.maxActive = maximum
	end)

	t.test("when full, the local player's effect stops the oldest other effect", function()
		local definition = define()
		local maximum = Runner.maxActive
		Runner.maxActive = Runner.count + 1
		local other = Runner.run(definition, nil, {}, false)
		local own = Runner.run(definition, nil, {}, true)
		expect.falsy(other:isPlaying())
		expect.truthy(own:isPlaying())
		own:stop()
		Runner.maxActive = maximum
	end)

	t.test("limit stops the oldest copy of the same effect", function()
		local definition = define({ limit = 1 })
		local first = Runner.run(definition, nil, {}, true)
		local second = Runner.run(definition, nil, {}, true)
		expect.falsy(first:isPlaying())
		expect.truthy(second:isPlaying())
		second:stop()
	end)

	t.test("a late packet from another player is skipped", function()
		local definition = define({ maxDelay = 0.5 })
		local handle = Runner.run(definition, nil, { sent = workspace:GetServerTimeNow() - 2 }, false)
		expect.equal(handle, nil)
	end)

	t.test("an error in play stops the effect and cleans up", function()
		local definition = define()
		definition.play = function(fx)
			fx:add(function() end)
			error("boom")
		end
		local before = Runner.count
		local handle = Runner.run(definition, nil, {}, true)
		task.wait()
		expect.falsy(handle:isPlaying())
		expect.equal(Runner.count, before)
	end)

	t.test("a pooled light goes back to the pool when the effect ends", function()
		Pool.clear("Light")
		local definition = define()
		definition.play = function(fx)
			fx:light(Vector3.zero, { time = 0, fadeIn = 0, fadeOut = 0 })
		end
		local handle = Runner.run(definition, nil, {}, true)
		handle:stop()
		expect.equal(Pool.size("Light"), 1)
		local again = define()
		local light = nil
		again.play = function(fx)
			light = fx:light(Vector3.zero, { time = 5 })
		end
		local second = Runner.run(again, nil, {}, true)
		task.wait()
		expect.equal(Pool.size("Light"), 0)
		expect.truthy(light and light.Parent)
		second:stop()
	end)

	t.test("accent colors a light and a crack through the color hook", function()
		local Hooks = require(root.Hooks)
		Hooks.reset()
		Hooks.set({ color = function()
			return Color3.new(1, 0, 0)
		end })
		local definition = define()
		local light, crack = nil, nil
		definition.play = function(fx)
			light = fx:light(Vector3.zero, { accent = true, time = 5 })
			crack = fx:crack(nil, CFrame.new(), { accent = true, time = 5 })
		end
		local handle = Runner.run(definition, nil, {}, true)
		task.wait()
		expect.equal(light:FindFirstChildOfClass("PointLight").Color, Color3.new(1, 0, 0))
		expect.equal(crack:FindFirstChildOfClass("Decal").Color3, Color3.new(1, 0, 0))
		handle:stop()
		Hooks.reset()
	end)
end
