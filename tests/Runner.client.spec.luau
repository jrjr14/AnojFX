return function(t, root)
	local Runner = require(root.Runner)
	local Bind = require(root.Bind)
	local Players = game:GetService("Players")
	local expect = t.expect

	local counter = 0
	local function define(options: { [string]: any }?)
		counter += 1
		local definition = {
			name = "RunnerClient" .. counter,
			play = function(fx)
				fx:linger(10)
			end,
		}
		for key, value in options or {} do
			definition[key] = value
		end
		return Runner.register(definition)
	end

	local function cameraPoint(distance: number): Vector3
		local camera = workspace.CurrentCamera.CFrame
		return camera.Position + camera.LookVector * distance
	end

	t.test("a nearby effect from another player has full detail", function()
		local definition = define()
		local handle = Runner.run(definition, nil, { at = cameraPoint(10) }, false)
		expect.equal(handle.context.detail, 1)
		handle:stop()
	end)

	t.test("a far effect from another player has less detail", function()
		local definition = define({ range = 600 })
		local handle = Runner.run(definition, nil, { at = cameraPoint(400) }, false)
		expect.truthy(handle.context.detail < 1)
		expect.truthy(handle.context.detail >= Runner.detailMin)
		handle:stop()
	end)

	t.test("detail = false keeps full detail far away", function()
		local definition = define({ range = 600, detail = false })
		local handle = Runner.run(definition, nil, { at = cameraPoint(400) }, false)
		expect.equal(handle.context.detail, 1)
		handle:stop()
	end)

	t.test("an effect beyond its range is skipped", function()
		local definition = define({ range = 50 })
		expect.equal(Runner.run(definition, nil, { at = cameraPoint(200) }, false), nil)
	end)

	t.test("an effect whose character did not stream in is skipped", function()
		local definition = define()
		expect.equal(Runner.run(definition, nil, { hasCharacter = true }, false), nil)
	end)

	t.test("a persistent effect ignores the active limit and keeps running", function()
		local definition = define()
		definition.play = function() end
		local maximum = Runner.maxActive
		Runner.maxActive = 1
		local filler = Runner.run(define(), nil, { at = cameraPoint(5) }, true)
		local handle = Runner.run(definition, nil, { at = cameraPoint(5) }, false, true)
		task.wait(1)
		expect.truthy(handle and handle:isPlaying())
		handle:stop()
		filler:stop()
		Runner.maxActive = maximum
	end)

	t.test("a bound effect starts, restarts on a new value and stops when cleared", function()
		Bind.start(Runner)
		local values = {}
		counter += 1
		local name = "BindTest" .. counter
		Runner.register({
			name = name,
			play = function(fx, params)
				table.insert(values, params.value)
			end,
		})
		local model = Instance.new("Model")
		local part = Instance.new("Part")
		part.Anchored = true
		part.Parent = model
		model.PrimaryPart = part
		model.Parent = workspace
		Bind.set(model, name, 1)
		task.wait(0.1)
		expect.equal(values[1], 1)
		expect.equal(Bind.active(model)[1], name)
		Bind.set(model, name, 2)
		task.wait(0.1)
		expect.equal(values[2], 2)
		Bind.clear(model, name)
		task.wait(0.1)
		expect.equal(#Bind.active(model), 0)
		model:Destroy()
	end)

	t.test("a bound effect stops when its model leaves the game", function()
		Bind.start(Runner)
		counter += 1
		local name = "BindLeave" .. counter
		local handle = nil
		Runner.register({
			name = name,
			play = function(fx)
				handle = fx._handle
			end,
		})
		local model = Instance.new("Model")
		model.Parent = workspace
		Bind.set(model, name)
		task.wait(0.1)
		expect.truthy(handle and handle:isPlaying())
		model:Destroy()
		task.wait(0.1)
		expect.falsy(handle:isPlaying())
	end)

	t.test("finish lets a persistent effect fade before it stops", function()
		local finished = false
		local definition = define({
			play = function() end,
			finish = function(fx)
				finished = true
				fx:linger(0.4)
			end,
		})
		local handle = Runner.run(definition, nil, { at = cameraPoint(5) }, false, true)
		task.wait(0.1)
		handle:finish()
		expect.truthy(finished)
		task.wait(0.1)
		expect.truthy(handle:isPlaying())
		task.wait(0.9)
		expect.falsy(handle:isPlaying())
	end)

	t.test("finish without a finish function stops at once", function()
		local definition = define({ play = function() end })
		local handle = Runner.run(definition, nil, { at = cameraPoint(5) }, false, true)
		handle:finish()
		expect.falsy(handle:isPlaying())
	end)

	t.test("finishTime caps a finish that lingers too long", function()
		local definition = define({
			play = function() end,
			finishTime = 0.3,
			finish = function(fx)
				fx:linger(30)
			end,
		})
		local handle = Runner.run(definition, nil, { at = cameraPoint(5) }, false, true)
		handle:finish()
		task.wait(0.6)
		expect.falsy(handle:isPlaying())
	end)

	t.test("a cleared bound effect calls finish", function()
		Bind.start(Runner)
		counter += 1
		local name = "BindFinish" .. counter
		local finished = false
		Runner.register({
			name = name,
			play = function() end,
			finish = function(fx)
				finished = true
				fx:linger(0.2)
			end,
		})
		local model = Instance.new("Model")
		model.Parent = workspace
		Bind.set(model, name)
		task.wait(0.1)
		Bind.clear(model, name)
		task.wait(0.05)
		expect.truthy(finished)
		model:Destroy()
	end)

	t.test("a bound effect on the local character is owned by the local player", function()
		local character = Players.LocalPlayer.Character
		if not character then
			error("needs a character")
		end
		Bind.start(Runner)
		counter += 1
		local name = "BindOwner" .. counter
		local owner = nil
		Runner.register({
			name = name,
			play = function(fx)
				owner = fx.owner
			end,
		})
		Bind.set(character, name)
		task.wait(0.1)
		expect.equal(owner, true)
		Bind.clear(character, name)
	end)
end
