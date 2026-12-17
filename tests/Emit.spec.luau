return function(t, root)
	local Emit = require(root.Emit)
	local Hooks = require(root.Hooks)
	local Scope = require(root.Scope)
	local expect = t.expect

	local function emitter(rate: number, enabled: boolean)
		local part = Instance.new("Part")
		part.Anchored = true
		part.Parent = workspace
		local particle = Instance.new("ParticleEmitter")
		particle.Rate = rate
		particle.Enabled = enabled
		particle.Parent = part
		return part, particle
	end

	t.test("scaleRate keeps the original rate when called again", function()
		local part, particle = emitter(20, true)
		Emit.scaleRate(particle, 0.5)
		Emit.scaleRate(particle, 0.5)
		expect.equal(particle.Rate, 10)
		Emit.scaleRate(particle, 1)
		expect.equal(particle.Rate, 20)
		part:Destroy()
	end)

	t.test("amount 0 turns a continuous emitter off", function()
		Hooks.reset()
		Hooks.set({ amount = function()
			return 0
		end })
		local part, particle = emitter(20, true)
		local scope = Scope.new()
		Emit.play(part, scope)
		expect.falsy(particle.Enabled)
		scope:destroy()
		part:Destroy()
		Hooks.reset()
	end)

	t.test("a continuous emitter runs at a lower rate with amount 0.5", function()
		Hooks.reset()
		Hooks.set({ amount = function()
			return 0.5
		end })
		local part, particle = emitter(30, true)
		local scope = Scope.new()
		local length = Emit.play(part, scope)
		expect.truthy(particle.Enabled)
		expect.equal(particle.Rate, 15)
		expect.equal(length, 0)
		scope:destroy()
		part:Destroy()
		Hooks.reset()
	end)

	t.test("start applies the amount to the rate", function()
		Hooks.reset()
		Hooks.set({ amount = function()
			return 0.25
		end })
		local part, particle = emitter(40, false)
		Emit.start(part)
		expect.truthy(particle.Enabled)
		expect.equal(particle.Rate, 10)
		part:Destroy()
		Hooks.reset()
	end)

	t.test("an EmitCount emitter is switched off and reports its length", function()
		Hooks.reset()
		local part, particle = emitter(10, true)
		particle.Lifetime = NumberRange.new(1, 2)
		particle:SetAttribute("EmitCount", 5)
		particle:SetAttribute("EmitDelay", 0.5)
		local scope = Scope.new()
		local length = Emit.play(part, scope)
		expect.falsy(particle.Enabled)
		expect.near(length, 2.5)
		scope:destroy()
		part:Destroy()
	end)
end
