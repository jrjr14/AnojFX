local Players = game:GetService("Players")

local Util = require(script.Parent.Util)
local Pool = require(script.Parent.Pool)

local Ground = {}

Ground.defaults = {
	crack = "rbxassetid://120553214432263",
	shockwave = "rbxassetid://10039693328",
}

local BLOCKED_MATERIALS = {
	[Enum.Material.Water] = true,
	[Enum.Material.Air] = true,
	[Enum.Material.ForceField] = true,
}

local function size(value, fallbackMin: number, fallbackMax: number): number
	if type(value) == "number" then
		return value
	elseif type(value) == "table" then
		return Util.range(value[1] or fallbackMin, value[2] or value[1] or fallbackMax)
	elseif typeof(value) == "NumberRange" then
		return Util.range(value.Min, value.Max)
	end
	return Util.range(fallbackMin, fallbackMax)
end

local function ignoreList(context): { Instance }
	local list = { context._runner.folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	if context.character then
		table.insert(list, context.character)
	end
	return list
end

Ground.ignore = ignoreList

local function surface(result: RaycastResult): (Enum.Material, Color3)
	local material = result.Material
	local hit = result.Instance
	if hit:IsA("BasePart") and not hit:IsA("Terrain") then
		return hit.Material, hit.Color
	end
	local ok, color = pcall(function()
		return workspace.Terrain:GetMaterialColor(material)
	end)
	return material, if ok then color else Color3.fromRGB(110, 100, 90)
end

local function makePart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function applySurface(part: BasePart, result: RaycastResult, options)
	local material, color = surface(result)
	if options.material then
		material = options.material
	end
	if options.color then
		color = options.color
	end
	pcall(function()
		part.Material = material
	end)
	part.Color = color
end

local function plane(context, cframe: CFrame, width: number, texture: string, options)
	local part = makePart("AnojFXDecal")
	part.Transparency = 1
	part.Size = Vector3.new(width, 0.05, width)
	part.CFrame = cframe * CFrame.new(0, options.lift or 0.04, 0)
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = texture
	decal.Color3 = context:_color(options, Color3.new(1, 1, 1))
	decal.Transparency = 1
	decal.ZIndex = options.zIndex or 1
	decal.Parent = part
	part.Parent = context._runner.folder
	context.scope:add(part)
	return part, decal
end

function Ground.texture(context, source: any): string
	if source == nil then
		return ""
	end
	if type(source) == "number" then
		return "rbxassetid://" .. source
	end
	if type(source) == "string" and string.find(source, "://", 1, true) then
		return source
	end
	local instance = if typeof(source) == "Instance" then source else context:asset(source)
	local id = instance:GetAttribute("AssetId")
	if id then
		return "rbxassetid://" .. tostring(id)
	end
	local ok, texture = pcall(function()
		return (instance :: any).Texture
	end)
	if ok and type(texture) == "string" then
		return texture
	end
	error(string.format("[AnojFX] '%s' is not a texture", instance:GetFullName()), 3)
end

function Ground.crack(context, texture, at, options)
	options = options or {}
	local cframe = Util.toCFrame(at) or context:ground()
	if options.rotate ~= false then
		cframe = cframe * CFrame.Angles(0, Util.range(0, math.pi * 2), 0)
	end
	local full = options.size or 16
	local grow = options.grow or 0.12
	local fadeIn = options.fadeIn or 0.05
	local hold = options.time or 3
	local fadeOut = options.fadeOut or 1
	local part, decal = plane(context, cframe, full * (options.start or 0.6), Ground.texture(context, texture or Ground.defaults.crack), options)
	context:tween(decal, fadeIn, { Transparency = options.transparency or 0 })
	context:tween(part, grow, { Size = Vector3.new(full, 0.05, full) }, "Back", "Out")
	context:linger(fadeIn + hold + fadeOut)
	context:delay(fadeIn + hold, function()
		context:tween(decal, fadeOut, { Transparency = 1 }, "Quad", "In")
	end)
	context:remove(part, fadeIn + hold + fadeOut)
	return part
end

function Ground.shockwave(context, at, options)
	options = options or {}
	local cframe = Util.toCFrame(at) or context:ground()
	local texture = Ground.texture(context, options.texture or Ground.defaults.shockwave)
	local count = options.count or 1
	local gap = options.gap or 0.08
	local first = nil
	for index = 1, count do
		local delay = (index - 1) * gap
		local from = options.from or 2
		local to = (options.size or 30) * (1 - (index - 1) * 0.15)
		local time = options.time or 0.5
		local part, decal = plane(context, cframe * CFrame.Angles(0, Util.range(0, math.pi * 2), 0), from, texture, options)
		local function start()
			decal.Transparency = options.transparency or 0
			context:tween(part, time, { Size = Vector3.new(to, 0.05, to) }, options.style or "Quint", "Out")
			context:tween(decal, time, { Transparency = 1 }, "Quad", "In")
		end
		context:linger(delay + time)
		if delay > 0 then
			context:delay(delay, start)
		else
			start()
		end
		context:remove(part, delay + time + 0.05)
		first = first or part
	end
	return first
end

function Ground.rocks(context, options)
	options = options or {}
	local center = Util.toCFrame(options.at) or context:ground()
	local count = options.count or 10
	local radius = options.radius or 8
	local tilt = math.rad(options.tilt or 35)
	local rise = options.rise or 0.15
	local hold = options.time or 3
	local sink = options.sink or 0.6
	local layers = options.layers or 1
	local ignore = ignoreList(context)
	local template = if options.template then context:asset(options.template) else nil
	local rocks = {}

	for layer = 1, layers do
		local layerRadius = radius * (1 + (layer - 1) * 0.35)
		local layerScale = 1 - (layer - 1) * 0.25
		local spin = Util.range(0, math.pi * 2)
		for index = 1, count do
			local angle = spin + (index / count) * math.pi * 2 + Util.range(-0.15, 0.15)
			local spot = center * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -layerRadius)
			local _, result = Util.ground(spot.Position, ignore, options.depth or 30)
			if result and not BLOCKED_MATERIALS[result.Material] then
				local width = size(options.size, 1.2, 2.2) * layerScale
				local rock: BasePart
				local pooled = false
				if template then
					local clone = template:Clone()
					if clone:IsA("BasePart") then
						rock = clone
					else
						clone:Destroy()
					end
				end
				if not rock then
					rock = Pool.take("Rock", function()
						return makePart("AnojFXRock")
					end)
					pooled = true
				end
				rock.Anchored = true
				rock.CanCollide = false
				rock.CanQuery = false
				rock.CanTouch = false
				rock.Transparency = if pooled then 0 else rock.Transparency
				rock.Size = Vector3.new(width, width * Util.range(0.8, 1.4), width * Util.range(0.8, 1.2))
				applySurface(rock, result, options)

				local base = Util.alignToNormal(result.Position, result.Normal)
				local goal = base
					* CFrame.Angles(0, angle, 0)
					* CFrame.Angles(tilt + Util.range(-0.15, 0.15), 0, Util.range(-0.3, 0.3))
					* CFrame.new(0, rock.Size.Y * 0.25, 0)
				local hidden = goal * CFrame.new(0, -rock.Size.Y * 1.5, 0)
				rock.CFrame = hidden
				if pooled then
					context:_pool("Rock", rock)
				else
					context.scope:add(rock)
				end
				rock.Parent = context._runner.folder

				local delay = if options.stagger then (index / count) * options.stagger else 0
				context:tween(rock, rise, { CFrame = goal }, "Back", "Out", delay)
				context:linger(delay + rise + hold + sink)
				context:delay(delay + rise + hold, function()
					context:tween(rock, sink, { CFrame = hidden }, "Quad", "In")
				end)
				context:remove(rock, delay + rise + hold + sink)
				table.insert(rocks, rock)
			end
		end
	end
	return rocks
end

function Ground.debris(context, options)
	options = options or {}
	local origin = Util.toCFrame(options.at) or context:ground()
	local count = options.count or 8
	local spread = options.spread or 50
	local lifetime = options.time or 3
	local fade = options.fade or 0.5
	local collide = options.collide ~= false
	local ignore = ignoreList(context)
	local _, result = Util.ground(origin.Position, ignore, 30)
	local direction = options.direction or origin.UpVector
	local pieces = {}

	for _ = 1, count do
		local width = size(options.size, 0.4, 1)
		local piece = Pool.take("Debris", function()
			return makePart("AnojFXDebris")
		end)
		piece.Transparency = 0
		piece.Size = Vector3.new(width, width * Util.range(0.6, 1.2), width * Util.range(0.7, 1.3))
		if result then
			applySurface(piece, result, options)
		else
			piece.Color = options.color or Color3.fromRGB(110, 100, 90)
			piece.Material = options.material or Enum.Material.Slate
		end
		piece.CFrame = CFrame.new(origin.Position + Vector3.new(0, width, 0)) * CFrame.Angles(Util.range(0, 6.28), Util.range(0, 6.28), Util.range(0, 6.28))
		piece.Anchored = false
		piece.CanCollide = collide
		piece.Massless = false
		context:_pool("Debris", piece)
		piece.Parent = context._runner.folder
		local speed = size(options.speed, 30, 55)
		piece.AssemblyLinearVelocity = Util.inCone(direction, spread) * speed
		piece.AssemblyAngularVelocity = Util.onSphere(Util.range(5, 15))
		context:tween(piece, fade, { Transparency = 1, Size = piece.Size * 0.3 }, "Quad", "In", lifetime)
		context:remove(piece, lifetime + fade)
		table.insert(pieces, piece)
	end
	return pieces
end

function Ground.bubble(context, at, options)
	options = options or {}
	local cframe = Util.toCFrame(at) or context:origin()
	local from = options.from or 1
	local to = options.size or 20
	local time = options.time or 0.6
	local shell: BasePart
	if options.mesh then
		local template = context:asset(options.mesh)
		local clone = template:Clone()
		if clone:IsA("BasePart") then
			shell = clone
		else
			clone:Destroy()
			error(string.format("[AnojFX] bubble mesh '%s' must be a BasePart or MeshPart", tostring(options.mesh)), 3)
		end
	else
		local ball = makePart("AnojFXBubble")
		ball.Shape = Enum.PartType.Ball
		shell = ball
	end
	shell.Name = "AnojFXBubble"
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Material = options.material or Enum.Material.ForceField
	shell.Color = context:_color(options, Color3.fromRGB(150, 210, 255))
	shell.Transparency = options.transparency or 0
	shell.Size = Vector3.one * from
	shell.CFrame = cframe
	shell.Parent = context._runner.folder
	context.scope:add(shell)
	context:tween(shell, time, { Size = Vector3.one * to }, options.style or "Quint", options.direction or "Out")
	context:tween(shell, time, { Transparency = 1 }, "Quad", "In")
	context:remove(shell, time)
	return shell
end

return Ground
