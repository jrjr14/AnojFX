return function(t, root)
	local Pool = require(root.Pool)
	local expect = t.expect

	local function make()
		return Instance.new("Part")
	end

	t.test("take creates a new item when the pool is empty", function()
		Pool.clear("TestA")
		local part = Pool.take("TestA", make)
		expect.truthy(part:IsA("Part"))
		part:Destroy()
	end)

	t.test("a returned item is taken again and leaves its parent", function()
		Pool.clear("TestB")
		local part = make()
		part.Parent = workspace
		Pool.give("TestB", part)
		expect.equal(part.Parent, nil)
		expect.equal(Pool.take("TestB", make), part)
		part:Destroy()
	end)

	t.test("items above the limit are destroyed", function()
		Pool.clear("TestC")
		local limit = Pool.limit
		Pool.limit = 1
		local first, second = make(), make()
		Pool.give("TestC", first)
		Pool.give("TestC", second)
		expect.equal(Pool.size("TestC"), 1)
		expect.throws(function()
			second.Parent = workspace
		end)
		Pool.limit = limit
		Pool.clear("TestC")
	end)

	t.test("clear empties one kind only", function()
		Pool.clear("TestD")
		Pool.clear("TestE")
		Pool.give("TestD", make())
		Pool.give("TestE", make())
		Pool.clear("TestD")
		expect.equal(Pool.size("TestD"), 0)
		expect.equal(Pool.size("TestE"), 1)
		Pool.clear("TestE")
	end)
end
