return function(t, root)
	local Curve = require(root.Curve)
	local expect = t.expect

	t.test("a straight curve has the distance between its ends as length", function()
		local curve = Curve.new({ Vector3.zero, Vector3.new(10, 0, 0) })
		expect.near(curve.length, 10, 1e-3)
	end)

	t.test("starts at the first point and ends at the last", function()
		local curve = Curve.new({ Vector3.zero, Vector3.new(0, 10, 0), Vector3.new(10, 0, 0) })
		expect.near((curve:position(0) - Vector3.zero).Magnitude, 0, 1e-3)
		expect.near((curve:position(1) - Vector3.new(10, 0, 0)).Magnitude, 0, 1e-3)
	end)

	t.test("moves at constant speed along a straight line", function()
		local curve = Curve.new({ Vector3.zero, Vector3.new(5, 0, 0), Vector3.new(10, 0, 0) })
		expect.near(curve:position(0.5).X, 5, 0.1)
	end)

	t.test("needs at least two points", function()
		expect.throws(function()
			Curve.new({ Vector3.zero })
		end)
	end)

	t.test("refuses points of the wrong type", function()
		expect.throws(function()
			Curve.new({ Vector3.zero, "nope" })
		end)
	end)
end
