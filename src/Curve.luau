local Util = require(script.Parent.Util)

local Curve = {}
Curve.__index = Curve

local SAMPLES = 32

local function point(value): Vector3
	local kind = typeof(value)
	if kind == "Vector3" then
		return value
	end
	local cframe = Util.toCFrame(value)
	if cframe then
		return cframe.Position
	end
	error("[AnojFX] curve points must be Vector3, CFrame, BasePart, Attachment or Model", 3)
end

function Curve.new(points: { any })
	assert(type(points) == "table" and #points >= 2, "[AnojFX] a curve needs at least 2 points")
	local self = setmetatable({}, Curve)
	self.points = points
	self.dynamic = false
	for _, value in points do
		if typeof(value) == "Instance" then
			self.dynamic = true
		end
	end
	self._table = {}
	self.length = 0
	self:rebuild()
	return self
end

function Curve:_resolve(): { Vector3 }
	local list = table.create(#self.points)
	for index, value in self.points do
		list[index] = point(value)
	end
	return list
end

function Curve:raw(t: number): Vector3
	local list = self:_resolve()
	return Util.bezier(math.clamp(t, 0, 1), table.unpack(list))
end

function Curve:rebuild()
	local list = self:_resolve()
	local lengths = self._table
	table.clear(lengths)
	lengths[1] = 0
	local previous = list[1]
	local total = 0
	for index = 1, SAMPLES do
		local current = Util.bezier(index / SAMPLES, table.unpack(list))
		total += (current - previous).Magnitude
		lengths[index + 1] = total
		previous = current
	end
	self.length = total
end

function Curve:parameter(alpha: number): number
	alpha = math.clamp(alpha, 0, 1)
	if self.length <= 0 then
		return alpha
	end
	local target = alpha * self.length
	local lengths = self._table
	local low, high = 1, #lengths
	while high - low > 1 do
		local middle = (low + high) // 2
		if lengths[middle] < target then
			low = middle
		else
			high = middle
		end
	end
	local span = lengths[high] - lengths[low]
	local fraction = if span > 0 then (target - lengths[low]) / span else 0
	return ((low - 1) + fraction) / SAMPLES
end

function Curve:position(alpha: number): Vector3
	return self:raw(self:parameter(alpha))
end

function Curve:cframe(alpha: number, up: Vector3?): CFrame
	local t = self:parameter(alpha)
	local here = self:raw(t)
	local ahead = self:raw(math.min(t + 0.01, 1))
	if (ahead - here).Magnitude < 1e-4 then
		local behind = self:raw(math.max(t - 0.01, 0))
		ahead = here + (here - behind)
	end
	if (ahead - here).Magnitude < 1e-4 then
		return CFrame.new(here)
	end
	return CFrame.lookAt(here, ahead, up or Vector3.yAxis)
end

return Curve
