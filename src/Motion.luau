local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Util = require(script.Parent.Util)

local Motion = {}

local TAU = math.pi * 2
local AXES = {
	X = Vector3.xAxis,
	Y = Vector3.yAxis,
	Z = Vector3.zAxis,
}

local targets = {}
local customs = {}
local connection: RBXScriptConnection? = nil
local started = false

Motion.range = 400

local function axis(value: any, fallback: Vector3): Vector3
	if typeof(value) == "Vector3" and value.Magnitude > 0 then
		return value.Unit
	elseif type(value) == "string" then
		return AXES[string.upper(value)] or fallback
	end
	return fallback
end

local function adapter(instance: Instance)
	if instance:IsA("Attachment") then
		return {
			get = function()
				return (instance :: Attachment).CFrame
			end,
			set = function(cframe)
				(instance :: Attachment).CFrame = cframe
			end,
			world = function()
				return (instance :: Attachment).WorldPosition
			end,
		}
	elseif instance:IsA("JointInstance") then
		local joint = instance :: JointInstance
		return {
			get = function()
				return joint.C0
			end,
			set = function(cframe)
				joint.C0 = cframe
			end,
			world = function()
				return if joint.Part0 then joint.Part0.Position else nil
			end,
		}
	elseif instance:IsA("AnimationConstraint") then
		local constraint = instance :: any
		return {
			get = function()
				return constraint.Transform
			end,
			set = function(cframe)
				constraint.Transform = cframe
			end,
			world = function()
				return if constraint.Attachment1 then constraint.Attachment1.WorldPosition else nil
			end,
		}
	elseif instance:IsA("BasePart") then
		local part = instance :: BasePart
		if not part.Anchored then
			for _, joint in part:GetJoints() do
				if joint:IsA("JointInstance") then
					local inner = joint :: JointInstance
					if inner.Part1 == part then
						return adapter(inner)
					elseif inner.Part0 == part then
						return {
							get = function()
								return inner.C1:Inverse()
							end,
							set = function(cframe)
								inner.C1 = cframe:Inverse()
							end,
							world = function()
								return part.Position
							end,
						}
					end
				elseif joint:IsA("AnimationConstraint") then
					return adapter(joint)
				end
			end
			warn(string.format("[AnojFX] Motion: '%s' is not anchored and has no Motor6D or Weld. Put the effect on an Attachment, or anchor the part.", part:GetFullName()))
			return nil
		end
		return {
			get = function()
				return part.CFrame
			end,
			set = function(cframe)
				part.CFrame = cframe
			end,
			world = function()
				return part.Position
			end,
		}
	elseif instance:IsA("Model") then
		local model = instance :: Model
		return {
			get = function()
				return model:GetPivot()
			end,
			set = function(cframe)
				model:PivotTo(cframe)
			end,
			world = function()
				return model:GetPivot().Position
			end,
		}
	end
	return nil
end

local function ensureLoop()
	if connection then
		return
	end
	connection = RunService.Heartbeat:Connect(function(dt)
		Motion._step(dt)
	end)
end

local function stopLoopIfIdle()
	if connection and next(targets) == nil and next(customs) == nil then
		connection:Disconnect()
		connection = nil
	end
end

local Handle = {}
Handle.__index = Handle

function Handle:stop()
	if not self.active then
		return
	end
	self.active = false
	if self.kind == "transform" then
		local entry = targets[self.instance]
		if entry then
			local index = table.find(entry.list, self)
			if index then
				table.remove(entry.list, index)
			end
			if #entry.list == 0 then
				targets[self.instance] = nil
				if self.instance.Parent then
					pcall(entry.adapter.set, entry.base)
				end
				if entry.destroying then
					entry.destroying:Disconnect()
				end
			end
		end
	else
		customs[self] = nil
		if self.restore then
			pcall(self.restore)
		end
	end
	stopLoopIfIdle()
end

function Handle:isActive(): boolean
	return self.active
end

function Handle:set(key: string, value: any)
	self.options[key] = value
end

Handle.Destroy = Handle.stop
Handle.destroy = Handle.stop
Handle.Stop = Handle.stop

local function addTransform(instance: Instance, options, offset: (handle: any, time: number, dt: number, entry: any) -> CFrame?, drive: ((handle: any, dt: number, entry: any) -> CFrame?)?)
	local entry = targets[instance]
	if not entry then
		local found = adapter(instance)
		if not found then
			return nil
		end
		local base = found.get()
		entry = {
			adapter = found,
			base = base,
			applied = base,
			offset = CFrame.identity,
			list = {},
		}
		entry.destroying = instance.Destroying:Connect(function()
			for _, handle in table.clone(entry.list) do
				handle:stop()
			end
		end)
		targets[instance] = entry
	end
	local handle = setmetatable({
		instance = instance,
		options = options,
		kind = "transform",
		active = true,
		started = os.clock(),
		phase = if options.sync then 0 else Util.range(0, 1000),
		state = {},
		offset = offset,
		drive = drive,
	}, Handle)
	table.insert(entry.list, handle)
	ensureLoop()
	return handle
end

local function addCustom(options, step: (handle: any, time: number, dt: number) -> (), restore: (() -> ())?)
	local handle = setmetatable({
		options = options,
		kind = "custom",
		active = true,
		started = os.clock(),
		phase = if options.sync then 0 else Util.range(0, 1000),
		state = {},
		step = step,
		restore = restore,
	}, Handle)
	customs[handle] = true
	ensureLoop()
	return handle
end

local function visible(entry): boolean
	local range = Motion.range
	if range == math.huge or not RunService:IsClient() then
		return true
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return true
	end
	local ok, position = pcall(entry.adapter.world)
	if not ok or typeof(position) ~= "Vector3" then
		return true
	end
	return (position - camera.CFrame.Position).Magnitude <= range
end

function Motion._step(dt: number)
	local now = os.clock()
	for instance, entry in targets do
		if instance.Parent == nil then
			for _, handle in table.clone(entry.list) do
				handle:stop()
			end
			continue
		end
		if not visible(entry) then
			continue
		end
		local current = entry.adapter.get()
		if current ~= entry.applied then
			entry.base = current * entry.offset:Inverse()
		end
		local base = entry.base
		local offset = CFrame.identity
		for _, handle in entry.list do
			if handle.drive then
				local ok, result = pcall(handle.drive, handle, dt, entry)
				if ok and typeof(result) == "CFrame" then
					base = result
				end
			end
		end
		entry.base = base
		for _, handle in entry.list do
			local ok, result = pcall(handle.offset, handle, now - handle.started + handle.phase, dt, entry)
			if ok and typeof(result) == "CFrame" then
				offset = offset * result
			elseif not ok then
				warn("[AnojFX] Motion error:", result)
				handle:stop()
			end
		end
		entry.offset = offset
		local final = base * offset
		local ok = pcall(entry.adapter.set, final)
		if ok then
			entry.applied = entry.adapter.get()
		end
	end
	for handle in customs do
		local ok, problem = pcall(handle.step, handle, now - handle.started + handle.phase, dt)
		if not ok then
			warn("[AnojFX] Motion error:", problem)
			handle:stop()
		end
	end
end

local function none()
	return CFrame.identity
end

function Motion.bob(instance: Instance, options: { [string]: any }?)
	return addTransform(instance, options or {}, function(handle, time)
		local o = handle.options
		local wave = math.sin(time * (o.speed or 0.5) * TAU)
		local move = if typeof(o.move) == "Vector3" then o.move else axis(o.axis, Vector3.yAxis) * (o.height or 0.5)
		local tilt = math.rad(o.tilt or 0)
		local sway = math.cos(time * (o.speed or 0.5) * TAU)
		return CFrame.new(move * wave) * CFrame.Angles(tilt * sway, 0, tilt * wave)
	end)
end

function Motion.spin(instance: Instance, options: { [string]: any }?)
	return addTransform(instance, options or {}, function(handle, time, dt)
		local o = handle.options
		local speed = o.speed or 90
		if o.pulseSpeed then
			local period = o.pulseTime or 3
			local blend = 0.5 - 0.5 * math.cos(time / period * TAU)
			speed = speed + (o.pulseSpeed - speed) * blend
		end
		handle.state.angle = ((handle.state.angle or 0) + math.rad(speed) * dt) % TAU
		return CFrame.fromAxisAngle(axis(o.axis, Vector3.yAxis), handle.state.angle)
	end)
end

function Motion.jitter(instance: Instance, options: { [string]: any }?)
	return addTransform(instance, options or {}, function(handle, time)
		local o = handle.options
		local amount = o.amount or 0.3
		local speed = o.speed or 20
		local rotation = math.rad(o.rotation or 0)
		local t = time * speed
		local seed = handle.phase
		local x = math.noise(t, seed, 0.5)
		local y = math.noise(seed, t, 1.5)
		local z = math.noise(t, 2.5, seed)
		return CFrame.new(Vector3.new(x, y, z) * amount * 2) * CFrame.Angles(x * rotation, y * rotation, z * rotation)
	end)
end

local SHAPES = {
	Figure8 = function(theta)
		return math.sin(theta), math.sin(theta * 2) * 0.5
	end,
	Circle = function(theta)
		return math.cos(theta), math.sin(theta)
	end,
	Line = function(theta)
		return math.sin(theta), 0
	end,
	Square = function(theta)
		local t = (theta / TAU) % 1 * 4
		local side = math.floor(t)
		local f = t - side
		if side == 0 then
			return -1 + 2 * f, -1
		elseif side == 1 then
			return 1, -1 + 2 * f
		elseif side == 2 then
			return 1 - 2 * f, 1
		end
		return -1, 1 - 2 * f
	end,
	Wave = function(theta)
		return (theta / TAU) % 1 * 2 - 1, math.sin(theta * 3) * 0.3
	end,
}

Motion.shapes = SHAPES

function Motion.path(instance: Instance, options: { [string]: any }?)
	return addTransform(instance, options or {}, function(handle, time)
		local o = handle.options
		local shape = SHAPES[o.shape or "Figure8"] or SHAPES.Figure8
		local a, b = shape(time * (o.speed or 0.25) * TAU)
		local size = o.size or 4
		local plane = string.upper(o.plane or "XY")
		local offset
		if plane == "XZ" then
			offset = Vector3.new(a, 0, b)
		elseif plane == "YZ" then
			offset = Vector3.new(0, a, b)
		else
			offset = Vector3.new(a, b, 0)
		end
		return CFrame.new(offset * size)
	end)
end

local Dynamics = {}
Dynamics.__index = Dynamics

function Dynamics.new(frequency: number, damping: number, response: number, initial: Vector3)
	local self = setmetatable({}, Dynamics)
	self:configure(frequency, damping, response)
	self.previous = initial
	self.value = initial
	self.velocity = Vector3.zero
	return self
end

function Dynamics:configure(frequency: number, damping: number, response: number)
	local f = math.max(frequency, 0.01)
	self.k1 = damping / (math.pi * f)
	self.k2 = 1 / ((TAU * f) ^ 2)
	self.k3 = response * damping / (TAU * f)
end

function Dynamics:update(dt: number, target: Vector3): Vector3
	if dt <= 0 then
		return self.value
	end
	local targetVelocity = (target - self.previous) / dt
	self.previous = target
	local k2 = math.max(self.k2, dt * dt / 2 + dt * self.k1 / 2, dt * self.k1)
	self.value += self.velocity * dt
	self.velocity += dt * (target + self.k3 * targetVelocity - self.value - self.k1 * self.velocity) / k2
	return self.value
end

Motion.Dynamics = Dynamics

function Motion.spring(instance: Instance, follow: any, options: { [string]: any }?)
	local config = options or {}
	config.target = follow
	return addTransform(instance, config, none, function(handle, dt, entry)
		local o = handle.options
		local goal = Util.toCFrame(o.target)
		if not goal then
			return nil
		end
		if o.offset then
			goal = goal * (if typeof(o.offset) == "Vector3" then CFrame.new(o.offset) else o.offset)
		end
		local state = handle.state
		local frequency, damping, response = o.frequency or 2, o.damping or 0.5, o.response or 1
		if not state.position then
			state.position = Dynamics.new(frequency, damping, response, goal.Position)
			state.look = Dynamics.new(frequency, damping, response, goal.LookVector)
			state.up = Dynamics.new(frequency, damping, response, goal.UpVector)
		end
		state.position:configure(frequency, damping, response)
		state.look:configure(frequency, damping, response)
		state.up:configure(frequency, damping, response)
		local position = state.position:update(dt, goal.Position)
		if o.rotate == false then
			return CFrame.new(position) * (entry.base - entry.base.Position)
		end
		local look = state.look:update(dt, goal.LookVector)
		local up = state.up:update(dt, goal.UpVector)
		if look.Magnitude < 1e-3 then
			return CFrame.new(position) * (goal - goal.Position)
		end
		return CFrame.lookAt(position, position + look, if up.Magnitude > 1e-3 then up else Vector3.yAxis)
	end)
end

local COLOR_PROPERTIES = {
	BasePart = "Color",
	Light = "Color",
	Fire = "Color",
	Sparkles = "SparkleColor",
	Decal = "Color3",
	Texture = "Color3",
	Highlight = "FillColor",
	GuiObject = "BackgroundColor3",
	TextLabel = "TextColor3",
	TextButton = "TextColor3",
	TextBox = "TextColor3",
	ImageLabel = "ImageColor3",
	ImageButton = "ImageColor3",
	UIStroke = "Color",
}
local SEQUENCE_CLASSES = { "ParticleEmitter", "Beam", "Trail", "UIGradient" }

local function shiftColor(color: Color3, hue: number, mode: string, options): Color3
	if mode == "solid" then
		return Color3.fromHSV(hue % 1, options.saturation or 1, options.value or 1)
	end
	local h, s, v = color:ToHSV()
	return Color3.fromHSV((h + hue) % 1, s, v)
end

local function shiftSequence(sequence: ColorSequence, hue: number, mode: string, options): ColorSequence
	local keypoints = {}
	for index, keypoint in sequence.Keypoints do
		keypoints[index] = ColorSequenceKeypoint.new(keypoint.Time, shiftColor(keypoint.Value, hue, mode, options))
	end
	return ColorSequence.new(keypoints)
end

local function colorEntries(root: Instance, ignore: { [string]: boolean }, ignoreTag: string?)
	local entries = {}
	local function consider(instance: Instance)
		if ignore[instance.ClassName] or (ignoreTag and instance:HasTag(ignoreTag)) then
			return
		end
		for _, className in SEQUENCE_CLASSES do
			if instance:IsA(className) then
				table.insert(entries, { instance = instance, property = "Color", original = (instance :: any).Color, sequence = true })
				return
			end
		end
		local specific = COLOR_PROPERTIES[instance.ClassName]
		if specific then
			table.insert(entries, { instance = instance, property = specific, original = (instance :: any)[specific] })
			return
		end
		for className, property in COLOR_PROPERTIES do
			if instance:IsA(className) then
				table.insert(entries, { instance = instance, property = property, original = (instance :: any)[property] })
				return
			end
		end
	end
	consider(root)
	for _, descendant in root:GetDescendants() do
		consider(descendant)
	end
	return entries
end

function Motion.rainbow(instance: Instance, options: { [string]: any }?)
	local config = options or {}
	local ignore = {}
	for _, className in config.ignore or {} do
		ignore[className] = true
	end
	local entries = colorEntries(instance, ignore, config.ignoreTag)
	local handle
	handle = addCustom(config, function(self, time)
		local o = self.options
		local hue = (time / (o.time or 4)) % 1
		local mode = o.mode or "shift"
		for _, entry in entries do
			if entry.instance.Parent then
				if entry.sequence then
					(entry.instance :: any)[entry.property] = shiftSequence(entry.original, hue, mode, o)
				else
					(entry.instance :: any)[entry.property] = shiftColor(entry.original, hue, mode, o)
				end
			end
		end
		if instance.Parent == nil then
			self:stop()
		end
	end, function()
		for _, entry in entries do
			if entry.instance.Parent then
				pcall(function()
					(entry.instance :: any)[entry.property] = entry.original
				end)
			end
		end
	end)
	return handle
end

local function scaleSequence(sequence: NumberSequence, factor: number): NumberSequence
	local keypoints = {}
	for index, keypoint in sequence.Keypoints do
		keypoints[index] = NumberSequenceKeypoint.new(keypoint.Time, keypoint.Value * factor, keypoint.Envelope * factor)
	end
	return NumberSequence.new(keypoints)
end

local function findSound(instance: Instance): Sound?
	local holder = instance:FindFirstChild("AudioSound")
	if holder and holder:IsA("ObjectValue") and holder.Value and holder.Value:IsA("Sound") then
		return holder.Value :: Sound
	end
	return instance:FindFirstChildWhichIsA("Sound", true)
		or (instance.Parent and instance.Parent:FindFirstChildWhichIsA("Sound", true))
end

function Motion.audio(instance: Instance, sound: Sound?, options: { [string]: any }?)
	local config = options or {}
	local source = sound or findSound(instance)
	if not source then
		warn(string.format("[AnojFX] Motion.audio: no Sound found for '%s'", instance:GetFullName()))
		return nil
	end
	local emitters = {}
	local lights = {}
	for _, item in Util.each(instance) do
		if item:IsA("ParticleEmitter") then
			table.insert(emitters, { instance = item, size = item.Size, timeScale = item.TimeScale })
		elseif item:IsA("Light") then
			table.insert(lights, { instance = item, brightness = item.Brightness })
		end
	end
	if config.autoplay and not source.IsPlaying then
		source:Play()
	end
	local handle = addCustom(config, function(self, _, dt)
		local o = self.options
		if instance.Parent == nil or source.Parent == nil then
			self:stop()
			return
		end
		local raw = math.clamp(source.PlaybackLoudness / (o.divisor or 400), o.min or 0.1, o.max or 3)
		local smooth = self.state.level or raw
		smooth += (raw - smooth) * math.clamp(dt * (o.smooth or 12), 0, 1)
		local previous = self.state.level
		self.state.level = smooth
		if previous and math.abs(previous - smooth) < 0.005 then
			return
		end
		local strength = o.strength or 1
		local mode = string.lower(o.mode or "size")
		local factor = 1 + (smooth - 1) * strength
		for _, entry in emitters do
			if mode == "size" or mode == "both" then
				entry.instance.Size = scaleSequence(entry.size, math.max(factor, 0))
			end
			if mode == "timescale" or mode == "both" then
				entry.instance.TimeScale = math.clamp(entry.timeScale * smooth * strength, 0, 1)
			end
		end
		for _, entry in lights do
			entry.instance.Brightness = entry.brightness * math.max(factor, 0)
		end
	end, function()
		for _, entry in emitters do
			if entry.instance.Parent then
				entry.instance.Size = entry.size
				entry.instance.TimeScale = entry.timeScale
			end
		end
		for _, entry in lights do
			if entry.instance.Parent then
				entry.instance.Brightness = entry.brightness
			end
		end
	end)
	return handle
end

local TAGS = {
	AnojBob = { prefix = "Bob", create = Motion.bob },
	AnojSpin = { prefix = "Spin", create = Motion.spin },
	AnojJitter = { prefix = "Jitter", create = Motion.jitter },
	AnojPath = { prefix = "Path", create = Motion.path },
	AnojRainbow = { prefix = "Rainbow", create = Motion.rainbow },
	AnojSpring = {
		prefix = "Spring",
		create = function(instance, options)
			local holder = instance:FindFirstChild("SpringTarget")
			local target = holder and holder:IsA("ObjectValue") and holder.Value
			if not target then
				warn(string.format("[AnojFX] tag AnojSpring on '%s' needs an ObjectValue named 'SpringTarget'", instance:GetFullName()))
				return nil
			end
			return Motion.spring(instance, target, options)
		end,
	},
	AnojAudio = {
		prefix = "Audio",
		create = function(instance, options)
			return Motion.audio(instance, nil, options)
		end,
	},
}

Motion.tags = TAGS

local function readOptions(instance: Instance, prefix: string)
	local options = {}
	for name, value in instance:GetAttributes() do
		if string.sub(name, 1, #prefix) == prefix and #name > #prefix then
			local key = string.sub(name, #prefix + 1)
			options[string.lower(string.sub(key, 1, 1)) .. string.sub(key, 2)] = value
		end
	end
	return options
end

function Motion.start()
	if started then
		return
	end
	started = true
	for tag, info in TAGS do
		local handles = {}
		local watchers = {}
		local function attach(instance: Instance)
			if handles[instance] then
				return
			end
			local options = readOptions(instance, info.prefix)
			local ok, handle = pcall(info.create, instance, options)
			if not ok then
				warn(string.format("[AnojFX] tag %s on '%s' error: %s", tag, instance:GetFullName(), tostring(handle)))
				return
			end
			if not handle then
				return
			end
			handles[instance] = handle
			watchers[instance] = instance.AttributeChanged:Connect(function(name)
				if string.sub(name, 1, #info.prefix) == info.prefix and #name > #info.prefix then
					local key = string.sub(name, #info.prefix + 1)
					handle.options[string.lower(string.sub(key, 1, 1)) .. string.sub(key, 2)] = instance:GetAttribute(name)
				end
			end)
		end
		local function detach(instance: Instance)
			local handle = handles[instance]
			if handle then
				handles[instance] = nil
				handle:stop()
			end
			local watcher = watchers[instance]
			if watcher then
				watchers[instance] = nil
				watcher:Disconnect()
			end
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(attach)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(detach)
		for _, instance in CollectionService:GetTagged(tag) do
			task.spawn(attach, instance)
		end
	end
end

function Motion.stopAll(instance: Instance?)
	for target, entry in table.clone(targets) do
		if instance == nil or target == instance then
			for _, handle in table.clone(entry.list) do
				handle:stop()
			end
		end
	end
	if instance == nil then
		for handle in table.clone(customs) do
			handle:stop()
		end
	end
end

return Motion
