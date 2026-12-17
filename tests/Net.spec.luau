return function(t, root)
	local Net = require(root.Net)
	local Players = game:GetService("Players")
	local expect = t.expect

	t.test("drops NaN and infinite numbers", function()
		local clean = Net.sanitize({ a = 0 / 0, b = math.huge, c = 4 }, 0)
		expect.equal(clean.a, nil)
		expect.equal(clean.b, nil)
		expect.equal(clean.c, 4)
	end)

	t.test("drops vectors and CFrames with NaN", function()
		local clean = Net.sanitize({
			good = Vector3.new(1, 2, 3),
			bad = Vector3.new(0 / 0, 0, 0),
			frame = CFrame.new(math.huge, 0, 0),
		}, 0)
		expect.equal(clean.good, Vector3.new(1, 2, 3))
		expect.equal(clean.bad, nil)
		expect.equal(clean.frame, nil)
	end)

	t.test("cuts long strings to 200 characters", function()
		local clean = Net.sanitize({ text = string.rep("a", 500) }, 0)
		expect.equal(#clean.text, 200)
	end)

	t.test("stops at depth 3", function()
		local clean = Net.sanitize({ a = { b = { c = { d = 1 } } } }, 0)
		expect.truthy(clean.a.b)
		expect.equal(clean.a.b.c, nil)
	end)

	t.test("keeps at most 32 keys", function()
		local input = {}
		for index = 1, 50 do
			input[index] = index
		end
		local clean = Net.sanitize(input, 0)
		local count = 0
		for _ in clean do
			count += 1
		end
		expect.equal(count, 32)
	end)

	t.test("drops functions and threads", function()
		local clean = Net.sanitize({ f = print, co = coroutine.create(print), ok = true }, 0)
		expect.equal(clean.f, nil)
		expect.equal(clean.co, nil)
		expect.equal(clean.ok, true)
	end)

	t.test("marks params that carry a character", function()
		local model = Instance.new("Model")
		expect.equal(Net.mark({ character = model }).hasCharacter, true)
		expect.equal(Net.mark({}).hasCharacter, nil)
	end)

	t.test("players far outside the range do not receive the effect", function()
		local player = Players:GetPlayers()[1]
		if not player or not player.Character then
			error("needs one player with a character")
		end
		local far = player.Character:GetPivot().Position + Vector3.new(5000, 0, 0)
		local list = Net.recipients({ range = 100 }, nil, { at = far }, nil)
		expect.equal(table.find(list, player), nil)
	end)

	t.test("players inside the range, and the owner, receive the effect", function()
		local player = Players:GetPlayers()[1]
		if not player or not player.Character then
			error("needs one player with a character")
		end
		local near = player.Character:GetPivot().Position
		expect.truthy(table.find(Net.recipients({ range = 100 }, nil, { at = near }, nil), player))
		local far = near + Vector3.new(5000, 0, 0)
		expect.truthy(table.find(Net.recipients({ range = 100 }, player, { at = far }, nil), player))
	end)

	t.test("an infinite range reaches everyone", function()
		local player = Players:GetPlayers()[1]
		if not player then
			error("needs one player")
		end
		local far = Vector3.new(1e6, 0, 0)
		expect.truthy(table.find(Net.recipients({ range = math.huge }, nil, { at = far }, nil), player))
	end)
end
