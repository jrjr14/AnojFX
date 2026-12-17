return function(t, root)
	local Tween = require(root.Tween)
	local expect = t.expect

	t.test("every custom easing starts at 0 and ends at 1", function()
		for _, style in { "Smooth", "Smoother", "Spring", "SoftSpring", "HardSpring", "Snap", "Steps" } do
			expect.near(Tween.ease(style, "Out", 0), 0, 1e-3)
			expect.near(Tween.ease(style, "Out", 1), 1, 1e-3)
		end
	end)

	t.test("Punch returns to the start", function()
		expect.near(Tween.ease("Punch", "Out", 0), 0, 1e-3)
		expect.near(Tween.ease("Punch", "Out", 1), 0, 1e-3)
	end)

	t.test("a custom tween reaches its goal", function()
		local part = Instance.new("Part")
		part.Anchored = true
		part.Transparency = 0
		part.Parent = workspace
		local tween = Tween.play(part, 0.1, { Transparency = 1 }, "Smooth")
		tween:Wait()
		expect.equal(part.Transparency, 1)
		part:Destroy()
	end)

	t.test("a newer custom tween takes over the same property", function()
		local part = Instance.new("Part")
		part.Anchored = true
		part.Parent = workspace
		local first = Tween.play(part, 1, { Transparency = 1 }, "Smooth")
		local second = Tween.play(part, 0.05, { Transparency = 0.5 }, "Smooth")
		second:Wait()
		task.wait(0.1)
		expect.equal(first.PlaybackState, Enum.PlaybackState.Cancelled)
		expect.equal(part.Transparency, 0.5)
		part:Destroy()
	end)
end
