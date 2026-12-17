local Util = {}

local random = Random.new()
Util.random = random

local EFFECT_CLASSES = { "ParticleEmitter", "Beam", "Trail", "Light", "Fire", "Smoke", "Sparkles" }

function Util.range(min: number, max: number): number
	return random:NextNumber(min, max)
end

function Util.int(min: number, max: number): number
	return random:NextInteger(min, max)
end

function Util.chance(probability: number): boolean
	return random:NextNumber() < probability
end

function Util.pick<T>(list: { T }): T?
	if #list == 0 then
		return nil
	end
	return list[random:NextInteger(1, #list)]
end

function Util.sign(): number
	return if random:NextNumber() < 0.5 then -1 else 1
end

function Util.lerp(a, b, alpha: number)
	if type(a) == "number" then
		return a + (b - a) * alpha
	end
	return a:Lerp(b, alpha)
end

function Util.remap(value: number, inMin: number, inMax: number, outMin: number, outMax: number): number
	local alpha = math.clamp((value - inMin) / (inMax - inMin), 0, 1)
	return outMin + (outMax - outMin) * alpha
end

function Util.bezier(alpha: number, ...)
	local points = { ... }
	while #points > 1 do
		local nextPoints = table.create(#points - 1)
		for index = 1, #points - 1 do
			nextPoints[index] = Util.lerp(points[index], points[index + 1], alpha)
		end
		points = nextPoints
	end
	return points[1]
end

function Util.onSphere(radius: number): Vector3
	return random:NextUnitVector() * radius
end

function Util.inSphere(radius: number): Vector3
	return random:NextUnitVector() * radius * random:NextNumber() ^ (1 / 3)
end

function Util.onCircle(radius: number, minRadius: number?): Vector3
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = if minRadius then random:NextNumber(minRadius, radius) else radius
	return Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
end

function Util.inCone(direction: Vector3, degrees: number): Vector3
	local axis = if math.abs(direction.Unit.Y) < 0.99 then Vector3.yAxis else Vector3.xAxis
	local side = direction:Cross(axis).Unit
	local tilt = CFrame.fromAxisAngle(side, math.rad(random:NextNumber(0, degrees)))
	local spin = CFrame.fromAxisAngle(direction.Unit, random:NextNumber(0, math.pi * 2))
	return spin:VectorToWorldSpace(tilt:VectorToWorldSpace(direction.Unit))
end

function Util.toCFrame(target, fallback: CFrame?): CFrame?
	local kind = typeof(target)
	if kind == "CFrame" then
		return target
	elseif kind == "Vector3" then
		return CFrame.new(target)
	elseif kind == "Instance" then
		if target:IsA("BasePart") then
			return target.CFrame
		elseif target:IsA("Attachment") then
			return target.WorldCFrame
		elseif target:IsA("Model") then
			return target:GetPivot()
		elseif target:IsA("Player") and target.Character then
			return target.Character:GetPivot()
		end
	end
	return fallback
end

function Util.origin(player: Player?, params: { [string]: any }): CFrame?
	local origin = Util.toCFrame(params.at)
	if not origin and typeof(params.character) == "Instance" then
		origin = Util.toCFrame(params.character)
	end
	if not origin and player and player.Character then
		origin = player.Character:GetPivot()
	end
	return origin
end

function Util.alignToNormal(position: Vector3, normal: Vector3): CFrame
	local axis = Vector3.yAxis:Cross(normal)
	if axis.Magnitude < 1e-4 then
		return if normal.Y >= 0 then CFrame.new(position) else CFrame.new(position) * CFrame.Angles(math.pi, 0, 0)
	end
	local angle = math.acos(math.clamp(Vector3.yAxis:Dot(normal), -1, 1))
	return CFrame.new(position) * CFrame.fromAxisAngle(axis.Unit, angle)
end

function Util.ground(position: Vector3, ignore: { Instance }?, depth: number?): (CFrame?, RaycastResult?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore or {}
	params.IgnoreWater = false
	local origin = position + Vector3.new(0, 4, 0)
	local result = workspace:Raycast(origin, Vector3.new(0, -(depth or 200), 0), params)
	if not result then
		return nil, nil
	end
	return Util.alignToNormal(result.Position, result.Normal), result
end

function Util.each(root: Instance, className: string?): { Instance }
	local found = {}
	if className == nil or root:IsA(className) then
		table.insert(found, root)
	end
	for _, descendant in root:GetDescendants() do
		if className == nil or descendant:IsA(className) then
			table.insert(found, descendant)
		end
	end
	return found
end

function Util.isEffect(instance: Instance): boolean
	for _, className in EFFECT_CLASSES do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

function Util.setEnabled(root: Instance, enabled: boolean)
	for _, instance in Util.each(root) do
		if Util.isEffect(instance) then
			(instance :: any).Enabled = enabled
		end
	end
end

function Util.scale(root: Instance, factor: number)
	if root:IsA("Model") then
		root:ScaleTo(root:GetScale() * factor)
		return
	end
	local holder = Instance.new("Model")
	local parent = root.Parent
	root.Parent = holder
	holder:ScaleTo(factor)
	root.Parent = parent
	holder:Destroy()
end

function Util.style(style: (string | Enum.EasingStyle)?): Enum.EasingStyle
	if typeof(style) == "EnumItem" then
		return style :: Enum.EasingStyle
	end
	if type(style) == "string" then
		local ok, item = pcall(function()
			return (Enum.EasingStyle :: any)[style]
		end)
		if ok and item then
			return item
		end
	end
	return Enum.EasingStyle.Quad
end

function Util.direction(direction: (string | Enum.EasingDirection)?): Enum.EasingDirection
	if typeof(direction) == "EnumItem" then
		return direction :: Enum.EasingDirection
	end
	if type(direction) == "string" then
		local ok, item = pcall(function()
			return (Enum.EasingDirection :: any)[direction]
		end)
		if ok and item then
			return item
		end
	end
	return Enum.EasingDirection.Out
end

function Util.tweenInfo(time: number?, style, direction, repeats: number?, reverses: boolean?, delay: number?): TweenInfo
	return TweenInfo.new(time or 0.5, Util.style(style), Util.direction(direction), repeats or 0, reverses or false, delay or 0)
end

return Util
