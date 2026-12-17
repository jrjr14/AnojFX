return function(t, root)
	local Scope = require(root.Scope)
	local expect = t.expect

	t.test("destroy cleans items in reverse order", function()
		local order = {}
		local scope = Scope.new()
		scope:add(function()
			table.insert(order, 1)
		end)
		scope:add(function()
			table.insert(order, 2)
		end)
		scope:destroy()
		expect.equal(order[1], 2)
		expect.equal(order[2], 1)
	end)

	t.test("remove cleans one item now and only once", function()
		local count = 0
		local scope = Scope.new()
		local item = function()
			count += 1
		end
		scope:add(item)
		expect.truthy(scope:remove(item))
		scope:destroy()
		expect.equal(count, 1)
	end)

	t.test("an item added after destroy is cleaned right away", function()
		local scope = Scope.new()
		scope:destroy()
		local part = Instance.new("Part")
		part.Parent = workspace
		scope:add(part)
		task.wait()
		expect.equal(part.Parent, nil)
	end)

	t.test("a custom cleaner is used", function()
		local scope = Scope.new()
		local seen = nil
		scope:add("value", function(item)
			seen = item
		end)
		scope:destroy()
		expect.equal(seen, "value")
	end)

	t.test("a failing cleaner does not stop the others", function()
		local scope = Scope.new()
		local cleaned = false
		scope:add(function()
			cleaned = true
		end)
		scope:add(function()
			error("boom")
		end)
		scope:destroy()
		expect.truthy(cleaned)
	end)
end
