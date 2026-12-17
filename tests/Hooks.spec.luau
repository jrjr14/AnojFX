return function(t, root)
	local Hooks = require(root.Hooks)
	local expect = t.expect

	t.test("amount is 1 without a hook", function()
		Hooks.reset()
		expect.equal(Hooks.amount(), 1)
	end)

	t.test("amount follows the hook and never goes below 0", function()
		Hooks.reset()
		Hooks.set({ amount = function()
			return -2
		end })
		expect.equal(Hooks.amount(), 0)
		Hooks.set({ amount = function()
			return 0.5
		end })
		expect.equal(Hooks.amount(), 0.5)
		Hooks.reset()
	end)

	t.test("amount ignores NaN and errors", function()
		Hooks.reset()
		Hooks.set({ amount = function()
			return 0 / 0
		end })
		expect.equal(Hooks.amount(), 1)
		Hooks.set({ amount = function()
			error("boom")
		end })
		expect.equal(Hooks.amount(), 1)
		Hooks.reset()
	end)

	t.test("shake false turns shaking off, a number scales it", function()
		Hooks.reset()
		Hooks.set({ shake = function()
			return false
		end })
		expect.equal(Hooks.shakeScale(nil), 0)
		Hooks.set({ shake = function()
			return 2
		end })
		expect.equal(Hooks.shakeScale(nil), 1)
		Hooks.set({ shake = function()
			return 0.25
		end })
		expect.equal(Hooks.shakeScale(nil), 0.25)
		Hooks.reset()
	end)

	t.test("false removes a hook", function()
		Hooks.reset()
		Hooks.set({ camera = function()
			return false
		end })
		expect.truthy(Hooks.has("camera"))
		Hooks.set({ camera = false })
		expect.falsy(Hooks.has("camera"))
	end)

	t.test("a hook that is not a function is refused", function()
		Hooks.reset()
		expect.throws(function()
			Hooks.set({ color = Color3.new(1, 0, 0) })
		end)
	end)
end
