local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Util = require(script.Parent.Util)
local Emit = require(script.Parent.Emit)
local Camera = require(script.Parent.Camera)
local Screen = require(script.Parent.Screen)
local Ground = require(script.Parent.Ground)
local Tween = require(script.Parent.Tween)
local Curve = require(script.Parent.Curve)
local Motion = require(script.Parent.Motion)
local Hooks = require(script.Parent.Hooks)
local Pool = require(script.Parent.Pool)

export type Target = CFrame | Vector3 | Instance

local Context = {}
Context.__index = Context

local followCount = 0

function Context.new(runner, definition, player: Player?, params: { [string]: any }, owner: boolean)
	local self = setmetatable({}, Context)
	self.name = definition.name
	self.definition = definition
	self.player = player
	self.params = params
	self.owner = owner
	self.started = os.clock()
	self.scope = nil
	self._runner = runner
	self._lingerUntil = 0
	self._spawned = {}
	self._handle = nil
	self._accent = nil
	self._hooked = {}
	self._tweens = {}
	self.latency = 0
	self.detail = 1

	local character = params.character
	if typeof(character) ~= "Instance" then
		character = player and player.Character or nil
	end
	self.character = character
	self.humanoid = character and character:FindFirstChildOfClass("Humanoid") or nil
	self.root = character
		and (character:FindFirstChild("HumanoidRootPart") or (character:IsA("Model") and character.PrimaryPart))
		or nil
	return self
end

function Context:isAlive(): boolean
	return self.scope ~= nil and self.scope:isAlive()
end

function Context:add<T>(item: T, cleaner: ((T) -> ())?): T
	return self.scope:add(item, cleaner)
end

function Context:linger(seconds: number)
	if seconds == math.huge or seconds ~= seconds then
		return
	end
	self._lingerUntil = math.max(self._lingerUntil, os.clock() + math.max(seconds, 0))
end

function Context:origin(): CFrame
	local at = Util.toCFrame(self.params.at)
	if at then
		return at
	end
	if self.root then
		return self.root.CFrame
	end
	return CFrame.identity
end

function Context:at(offset: CFrame | Vector3 | nil): CFrame
	local base = self:origin()
	if typeof(offset) == "Vector3" then
		return base * CFrame.new(offset)
	elseif typeof(offset) == "CFrame" then
		return base * offset
	end
	return base
end

function Context:ground(position: Vector3?, depth: number?): CFrame
	local from = position or self:origin().Position
	local ignore = { self._runner.folder }
	if self.character then
		table.insert(ignore, self.character)
	end
	local cframe = Util.ground(from, ignore, depth)
	if cframe then
		local look = self:origin().LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 1e-3 then
			return CFrame.lookAt(cframe.Position, cframe.Position + flat.Unit, cframe.UpVector)
		end
		return cframe
	end
	return CFrame.new(from - Vector3.new(0, 3, 0))
end

function Context:asset(name: string | Instance): Instance
	return self._runner.findAsset(self.definition, name)
end

local function prepareParts(root: Instance, anchored: boolean)
	for _, part in Util.each(root, "BasePart") do
		local basePart = part :: BasePart
		basePart.Anchored = anchored
		basePart.CanCollide = false
		basePart.CanQuery = false
		basePart.CanTouch = false
		if not anchored then
			basePart.Massless = true
		end
	end
end

local function wrap(instance: Instance): Instance
	if instance:IsA("PVInstance") then
		return instance
	end
	if instance:IsA("Folder") or instance:IsA("Configuration") then
		local model = Instance.new("Model")
		model.Name = instance.Name
		for _, child in instance:GetChildren() do
			child.Parent = model
		end
		instance:Destroy()
		return model
	end
	local holder = Instance.new("Part")
	holder.Name = instance.Name
	holder.Size = Vector3.one * 0.2
	holder.Transparency = 1
	holder.CastShadow = false
	if instance:IsA("Attachment") then
		instance.Parent = holder
	else
		local attachment = Instance.new("Attachment")
		attachment.Parent = holder
		instance.Parent = if instance:IsA("ParticleEmitter") then attachment else holder
	end
	return holder
end

function Context:spawn(asset: string | Instance, at: Target?, options: { [string]: any }?): Instance
	options = options or {}
	local template = self:asset(asset)
	local clone = wrap(template:Clone())

	local follow = options.follow
	if follow == true then
		follow = if typeof(at) == "Instance" and at:IsA("BasePart") then at else self.root
	end

	local cframe = Util.toCFrame(at)
	if not cframe then
		cframe = if options.ground then self:ground() else self:origin()
	end
	if options.offset then
		cframe = cframe * (if typeof(options.offset) == "Vector3" then CFrame.new(options.offset) else options.offset)
	end

	prepareParts(clone, not follow)
	if clone:IsA("Model") then
		clone:PivotTo(cframe)
	elseif clone:IsA("BasePart") then
		clone.CFrame = cframe
	end
	if options.scale and options.scale ~= 1 then
		Util.scale(clone, options.scale)
	end

	if follow and typeof(follow) == "Instance" and follow:IsA("BasePart") then
		for _, part in Util.each(clone, "BasePart") do
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = part :: BasePart
			weld.Part1 = follow
			weld.Parent = part
		end
	end

	self:_applyHooks(clone)
	clone.Parent = options.parent or self._runner.folder
	self.scope:add(clone)
	table.insert(self._spawned, clone)

	if options.lifetime then
		self.scope:add(task.delay(options.lifetime, function()
			self.scope:remove(clone)
		end))
	end

	if options.play ~= false then
		local length = Emit.play(clone, self.scope, (options.amount or 1) * self.detail)
		self:linger(length)
	end
	return clone
end

local function scaleSequence(sequence: NumberSequence, factor: number): NumberSequence
	local points = {}
	for _, point in sequence.Keypoints do
		table.insert(points, NumberSequenceKeypoint.new(point.Time, point.Value * factor, point.Envelope * factor))
	end
	return NumberSequence.new(points)
end

local function turnToward(part: BasePart, direction: any): CFrame
	if typeof(direction) ~= "Vector3" or direction.Magnitude < 1e-3 then
		return CFrame.identity
	end
	return CFrame.lookAlong(Vector3.zero, part.CFrame:VectorToObjectSpace(direction.Unit))
end

local function holderChildren(clone: Instance): ({ Instance }, boolean)
	if clone:IsA("Folder") or clone:IsA("Model") or clone:IsA("Configuration") then
		return clone:GetChildren(), true
	end
	return { clone }, false
end

function Context:attach(asset: string | Instance, part: BasePart?, options: { [string]: any }?): { Instance }
	options = options or {}
	local target = part or self.root
	if not target then
		return {}
	end
	local clone = self:asset(asset):Clone()
	local children, holder = holderChildren(clone)
	local offset = options.offset
	local shift = if typeof(offset) == "Vector3" then CFrame.new(offset) elseif typeof(offset) == "CFrame" then offset else CFrame.identity
	local turn = turnToward(target, options.direction)
	local scale = options.scale
	local placed = {}
	for _, child in children do
		if child:IsA("Attachment") then
			child.CFrame = shift * turn * child.CFrame
		elseif child:IsA("Highlight") then
			child.Adornee = options.adornee or target:FindFirstAncestorOfClass("Model") or target
		end
		if type(scale) == "number" and scale ~= 1 then
			for _, emitter in Util.each(child, "ParticleEmitter") do
				local particle = emitter :: ParticleEmitter
				particle.Size = scaleSequence(particle.Size, scale)
			end
		end
		self:_applyHooks(child)
		child.Parent = target
		self.scope:add(child)
		table.insert(placed, child)
	end
	if holder then
		clone:Destroy()
	end

	local lifetime = options.lifetime
	local longest = 0
	for _, child in placed do
		if child:IsA("Highlight") then
			local fade = child:GetAttribute("FadeTime")
			local time = if type(fade) == "number" then fade elseif type(lifetime) == "number" then lifetime else 0.3
			self:tween(child, time, { FillTransparency = 1, OutlineTransparency = 1 }, "Quad", "In")
			longest = math.max(longest, time)
		elseif options.play ~= false then
			longest = math.max(longest, Emit.play(child, self.scope, (options.amount or 1) * self.detail))
		end
	end
	self:linger(longest)

	if type(lifetime) == "number" then
		local tail = 0
		for _, child in placed do
			tail = math.max(tail, Emit.lifetime(child))
			for _, trail in Util.each(child, "Trail") do
				tail = math.max(tail, (trail :: Trail).Lifetime)
			end
		end
		self:linger(lifetime + tail)
		self:delay(lifetime, function()
			for _, child in placed do
				if child.Parent then
					Emit.stop(child)
				end
			end
		end)
		for _, child in placed do
			self:remove(child, lifetime + tail)
		end
	end
	return placed
end

function Context:mark(texture: any?, at: Target?, direction: Vector3?, options: { [string]: any }?): BasePart?
	options = options or {}
	local origin = Util.toCFrame(at) or self:origin()
	local ray = direction or -origin.UpVector
	if ray.Magnitude < 1e-3 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = Ground.ignore(self)
	local result = workspace:Raycast(origin.Position, ray.Unit * (options.depth or 8), params)
	if not result then
		return nil
	end
	return Ground.crack(self, texture, Util.alignToNormal(result.Position, result.Normal), options)
end

function Context:hitstop(duration: number, targets: { Instance }?, options: { [string]: any }?): () -> ()
	local speed = if options and type(options.speed) == "number" then options.speed else 0
	local frozen = {}
	for _, model in targets or { self.character } do
		if typeof(model) == "Instance" then
			local animator = model:FindFirstChildWhichIsA("Animator", true)
			if animator then
				for _, track in (animator :: Animator):GetPlayingAnimationTracks() do
					table.insert(frozen, { track = track, speed = track.Speed })
					track:AdjustSpeed(track.Speed * speed)
				end
			end
		end
	end
	local function restore()
		for _, entry in frozen do
			local track = entry.track
			if track.IsPlaying and math.abs(track.Speed - entry.speed * speed) < 1e-3 then
				track:AdjustSpeed(entry.speed)
			end
		end
		table.clear(frozen)
	end
	self.scope:add(restore)
	self:delay(math.max(duration, 0), function()
		self.scope:remove(restore)
	end)
	self:linger(duration)
	return function()
		self.scope:remove(restore)
	end
end

function Context:accent(): (Color3 | ColorSequence)?
	if self._accent == nil then
		local override = self.params.color
		local value = if typeof(override) == "Color3" or typeof(override) == "ColorSequence"
			then override
			else Hooks.call("color", self.player, self.params, self.name)
		local kind = typeof(value)
		self._accent = if kind == "Color3" or kind == "ColorSequence" then value else false
	end
	return self._accent or nil
end

function Context:_soundGroup(sound: Sound)
	if sound.SoundGroup or not Hooks.has("soundGroup") then
		return
	end
	local group = Hooks.call("soundGroup", sound, self.name)
	if typeof(group) == "Instance" and group:IsA("SoundGroup") then
		sound.SoundGroup = group
	end
end

function Context:_color(options: { [string]: any }, fallback: Color3): Color3
	if typeof(options.color) == "Color3" then
		return options.color
	end
	if options.accent == true then
		local accent = self:accent()
		if typeof(accent) == "ColorSequence" then
			return accent.Keypoints[1].Value
		elseif typeof(accent) == "Color3" then
			return accent
		end
	end
	return fallback
end

function Context:_pool(kind: string, part: Instance): Instance
	local tweens = {}
	local tracked = Util.each(part)
	for _, instance in tracked do
		self._tweens[instance] = tweens
	end
	self.scope:add(part, function(item)
		local list = self._tweens[item]
		for _, instance in tracked do
			self._tweens[instance] = nil
		end
		if list then
			for _, tween in list do
				pcall(tween.Cancel, tween)
			end
		end
		Pool.give(kind, item)
	end)
	return part
end

function Context:_applyHooks(root: Instance)
	if self._hooked[root] then
		return
	end
	self._hooked[root] = true
	local accent = self:accent()
	if accent then
		for _, instance in Util.each(root) do
			if instance:GetAttribute("Accent") == true then
				self:recolor(instance, accent)
			end
		end
	end
	if Hooks.has("soundGroup") then
		for _, sound in Util.each(root, "Sound") do
			self:_soundGroup(sound :: Sound)
		end
	end
end

function Context:play(target: Instance, amount: number?): number
	self:_applyHooks(target)
	local length = Emit.play(target, self.scope, (amount or 1) * self.detail)
	self:linger(length)
	return length
end

function Context:burst(target: Instance, count: number?)
	Emit.burst(target, count, self.detail)
	self:linger(Emit.lifetime(target))
end

function Context:stop(target: Instance)
	Emit.stop(target)
	self:linger(Emit.lifetime(target))
end

function Context:start(target: Instance)
	self:_applyHooks(target)
	Emit.start(target)
end

function Context:remove(target: Instance, after: number?)
	if after and after > 0 then
		self.scope:add(task.delay(after, function()
			self.scope:remove(target)
		end))
	else
		self.scope:remove(target)
	end
end

function Context:fadeOut(target: Instance, time: number?)
	local duration = time or 0.5
	Emit.stop(target)
	for _, instance in Util.each(target) do
		if instance:IsA("BasePart") then
			self:tween(instance, duration, { Transparency = 1 })
		elseif instance:IsA("Decal") or instance:IsA("Texture") then
			self:tween(instance, duration, { Transparency = 1 })
		elseif instance:IsA("Beam") then
			self:tween(instance, duration, { Width0 = 0, Width1 = 0 })
		elseif instance:IsA("Light") then
			self:tween(instance, duration, { Brightness = 0 })
		end
	end
	local finish = math.max(duration, Emit.lifetime(target))
	self:linger(finish)
	self:remove(target, finish)
end

function Context:texture(source): string
	return Ground.texture(self, source)
end

function Context:crack(texture: any?, at: Target?, options: { [string]: any }?): BasePart
	return Ground.crack(self, texture, at, options)
end

function Context:shockwave(at: Target?, options: { [string]: any }?): BasePart?
	return Ground.shockwave(self, at, options)
end

function Context:rocks(options: { [string]: any }?): { BasePart }
	return Ground.rocks(self, options)
end

function Context:debris(options: { [string]: any }?): { BasePart }
	return Ground.debris(self, options)
end

function Context:timeScale(target: Instance?, value: number, time: number?, style: any?, direction: any?)
	local roots = if target then { target } else self._spawned
	local scale = math.max(value, 0.01)
	for _, root in roots do
		if root.Parent then
			local longest = 0
			for _, emitter in Util.each(root, "ParticleEmitter") do
				local particle = emitter :: ParticleEmitter
				longest = math.max(longest, particle.Lifetime.Max / scale)
				if time and time > 0 then
					self:tween(particle, time, { TimeScale = scale }, style, direction)
				else
					particle.TimeScale = scale
				end
			end
			self:linger((time or 0) + longest)
		end
	end
end

function Context:recolor(target: Instance, color: Color3 | ColorSequence)
	local sequence = if typeof(color) == "ColorSequence" then color else ColorSequence.new(color)
	local single = if typeof(color) == "Color3" then color else (color :: ColorSequence).Keypoints[1].Value
	for _, instance in Util.each(target) do
		if instance:IsA("ParticleEmitter") or instance:IsA("Beam") or instance:IsA("Trail") then
			(instance :: any).Color = sequence
		elseif instance:IsA("Light") or instance:IsA("Fire") or instance:IsA("Sparkles") then
			(instance :: any).Color = single
		elseif instance:IsA("Decal") or instance:IsA("Texture") then
			(instance :: any).Color3 = single
		elseif instance:IsA("Highlight") then
			instance.FillColor = single
			instance.OutlineColor = single
		elseif instance:IsA("BasePart") and instance.Transparency < 1 then
			instance.Color = single
		end
	end
end

function Context:light(at: Target?, options: { [string]: any }?): BasePart
	options = options or {}
	local part = Pool.take("Light", function()
		local created = Instance.new("Part")
		created.Name = "AnojFXLight"
		created.Anchored = true
		created.CanCollide = false
		created.CanQuery = false
		created.CanTouch = false
		created.CastShadow = false
		created.Transparency = 1
		created.Size = Vector3.one * 0.2
		Instance.new("PointLight").Parent = created
		return created
	end)
	part.CFrame = Util.toCFrame(at) or self:origin()
	local light = part:FindFirstChildOfClass("PointLight") :: PointLight
	light.Color = self:_color(options, Color3.new(1, 1, 1))
	light.Range = options.range or 16
	light.Brightness = 0
	light.Shadows = options.shadows == true
	self:_pool("Light", part)
	part.Parent = self._runner.folder
	local fadeIn = options.fadeIn or 0.05
	local hold = options.time or 0.15
	local fadeOut = options.fadeOut or 0.4
	self:tween(light, fadeIn, { Brightness = options.brightness or 5 })
	self:linger(fadeIn + hold + fadeOut)
	self:delay(fadeIn + hold, function()
		self:tween(light, fadeOut, { Brightness = 0 })
	end)
	self:remove(part, fadeIn + hold + fadeOut)
	return part
end

function Context:highlight(target: Instance?, options: { [string]: any }?): Highlight?
	options = options or {}
	local adornee = target or self.character
	if not adornee then
		return nil
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "AnojFXHighlight"
	local color = self:_color(options, Color3.new(1, 1, 1))
	highlight.FillColor = color
	highlight.OutlineColor = options.outline or color
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.DepthMode = if options.onTop then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
	highlight.Parent = adornee
	self.scope:add(highlight)
	local fadeIn = options.fadeIn or 0.1
	local hold = options.time or 0.5
	local fadeOut = options.fadeOut or 0.4
	self:tween(highlight, fadeIn, { FillTransparency = options.fill or 0.5, OutlineTransparency = options.outlineTransparency or 0 })
	if hold ~= math.huge then
		self:linger(fadeIn + hold + fadeOut)
		self:delay(fadeIn + hold, function()
			self:tween(highlight, fadeOut, { FillTransparency = 1, OutlineTransparency = 1 })
		end)
		self:remove(highlight, fadeIn + hold + fadeOut)
	end
	return highlight
end

function Context:bubble(at: Target?, options: { [string]: any }?): BasePart
	return Ground.bubble(self, at, options)
end

local function placeAt(target: Instance, cframe: CFrame)
	if target:IsA("BasePart") then
		target.CFrame = cframe
	elseif target:IsA("Model") then
		target:PivotTo(cframe)
	elseif target:IsA("Attachment") then
		target.WorldCFrame = cframe
	end
end

function Context:curve(target: Instance, points: { any }, time: number, options: { [string]: any }?)
	options = options or {}
	local path = Curve.new(points)
	local style = options.style or "Linear"
	local direction = options.direction or "InOut"
	local face = options.face ~= false
	local rotation = CFrame.identity
	if not face then
		local start = Util.toCFrame(target)
		if start then
			rotation = start - start.Position
		end
	end
	self:loop(time, function(alpha)
		if path.dynamic then
			path:rebuild()
		end
		local eased = Tween.ease(style, direction, alpha)
		local cframe = if face then path:cframe(eased, options.up) else CFrame.new(path:position(eased)) * rotation
		if options.offset then
			cframe = cframe * options.offset
		end
		placeAt(target, cframe)
	end, options.done)
	return path
end

function Context:_motion(handle)
	if handle then
		self.scope:add(handle)
	end
	return handle
end

function Context:bob(target: Instance, options: { [string]: any }?)
	return self:_motion(Motion.bob(target, options))
end

function Context:spin(target: Instance, options: { [string]: any }?)
	return self:_motion(Motion.spin(target, options))
end

function Context:jitter(target: Instance, options: { [string]: any }?)
	return self:_motion(Motion.jitter(target, options))
end

function Context:path(target: Instance, options: { [string]: any }?)
	return self:_motion(Motion.path(target, options))
end

function Context:spring(target: Instance, follow: Target, options: { [string]: any }?)
	return self:_motion(Motion.spring(target, follow, options))
end

function Context:rainbow(target: Instance, options: { [string]: any }?)
	return self:_motion(Motion.rainbow(target, options))
end

function Context:audio(target: Instance, sound: Sound?, options: { [string]: any }?)
	return self:_motion(Motion.audio(target, sound, options))
end

function Context:tween(instance: Instance, time: number, goals: { [string]: any }, style: any?, direction: any?, delay: number?): any
	local tween = Tween.create(instance, time, goals, style, direction, delay)
	self.scope:add(tween)
	local pooled = self._tweens[instance]
	if pooled then
		table.insert(pooled, tween)
	end
	tween:Play()
	self:linger(time + (delay or 0))
	return tween
end

function Context:wait(what: any?): any
	local kind = typeof(what)
	if what == nil or kind == "number" then
		return task.wait(what)
	elseif kind == "Instance" and what:IsA("Tween") then
		if what.PlaybackState == Enum.PlaybackState.Playing or what.PlaybackState == Enum.PlaybackState.Begin then
			return what.Completed:Wait()
		end
		return what.PlaybackState
	elseif kind == "RBXScriptSignal" then
		return what:Wait()
	elseif kind == "table" and type(what.Wait) == "function" then
		return what:Wait()
	end
	return nil
end

function Context:delay(seconds: number, callback: (...any) -> (), ...): thread
	local args = table.pack(...)
	return self.scope:add(task.delay(seconds, function()
		self:_guard(callback, table.unpack(args, 1, args.n))
	end))
end

function Context:run(callback: (...any) -> (), ...): thread
	local args = table.pack(...)
	return self.scope:add(task.spawn(function()
		self:_guard(callback, table.unpack(args, 1, args.n))
	end))
end

function Context:loop(duration: number?, callback: (alpha: number, elapsed: number, dt: number) -> boolean?, done: (() -> ())?)
	local start = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		local elapsed = os.clock() - start
		local finished = duration ~= nil and elapsed >= duration
		local alpha = if duration and duration > 0 then math.min(elapsed / duration, 1) else 0
		local ok, result = pcall(callback, alpha, elapsed, dt)
		if not ok then
			warn(string.format("[AnojFX] loop in effect '%s' error: %s", self.name, tostring(result)))
		end
		if finished or result == false or not ok then
			self.scope:remove(connection)
			if done and ok then
				self:_guard(done)
			end
		end
	end)
	self.scope:add(connection)
	if duration then
		self:linger(duration)
	end
	return connection
end

function Context:every(interval: number, duration: number?, callback: (index: number) -> boolean?)
	return self:run(function()
		local start = os.clock()
		local index = 0
		while self:isAlive() and (duration == nil or os.clock() - start < duration) do
			index += 1
			if callback(index) == false then
				break
			end
			task.wait(interval)
		end
	end)
end

local function isName(value: any): boolean
	return type(value) == "string" and not string.find(value, "://", 1, true)
end

function Context:_point(): BasePart
	local part = Instance.new("Part")
	part.Name = "AnojFXPoint"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = self:origin()
	part.Parent = self._runner.folder
	task.delay(10, part.Destroy, part)
	return part
end

function Context:sound(sound: string | number | Sound, parent: Instance?, properties: { [string]: any }?): any
	if isName(sound) and Hooks.has("sound") then
		return Hooks.call("sound", sound, parent or self.root or self:_point(), self.name, properties)
	end
	local instance: Sound
	if typeof(sound) == "Instance" then
		instance = (sound :: Sound):Clone()
	else
		instance = Instance.new("Sound")
		instance.SoundId = if type(sound) == "number" then "rbxassetid://" .. sound else sound :: string
	end
	for property, value in properties or {} do
		(instance :: any)[property] = value
	end
	self:_soundGroup(instance)
	instance.Parent = parent or self.root or self._runner.folder
	self.scope:add(instance)
	instance:Play()
	if not instance.Looped then
		self.scope:add(instance.Ended:Connect(function()
			self.scope:remove(instance)
		end))
	end
	return instance
end

function Context:animation(animation: Animation | string | number, properties: { [string]: any }?): AnimationTrack?
	local humanoid = self.humanoid
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local source: any = animation
	properties = properties or {}
	if isName(animation) and Hooks.has("animation") then
		local resolved = Hooks.call("animation", animation, self.name)
		if type(resolved) == "table" then
			local merged = table.clone(properties :: { [string]: any })
			if merged.priority == nil then
				merged.priority = resolved.priority
			end
			if merged.looped == nil then
				merged.looped = resolved.looped
			end
			properties = merged
			source = resolved.id
		elseif resolved ~= nil then
			source = resolved
		end
	end
	if typeof(source) ~= "Instance" then
		local created = Instance.new("Animation")
		created.AnimationId = if type(source) == "number" then "rbxassetid://" .. source else tostring(source)
		self.scope:add(created)
		source = created
	end
	local track = animator:LoadAnimation(source :: Animation)
	properties = properties :: { [string]: any }
	if properties.priority then
		track.Priority = properties.priority
	end
	if properties.looped ~= nil then
		track.Looped = properties.looped
	end
	track:Play(properties.fade or 0.1, properties.weight or 1, properties.speed or 1)
	self.scope:add(track, function(item)
		item:Stop(0.2)
		task.delay(0.3, item.Destroy, item)
	end)
	return track
end

function Context:canUseCamera(): boolean
	local mode = self.definition.camera
	if mode == false or mode == "none" then
		return false
	end
	if Camera.locked() then
		return false
	end
	if mode ~= "all" and not self.owner then
		return false
	end
	if Hooks.has("camera") and Hooks.call("camera", self.player, self.params, self.name, self.owner) == false then
		return false
	end
	return true
end

function Context:canUseScreen(): boolean
	local mode = self.definition.screen
	if mode == false or mode == "none" then
		return false
	end
	if mode == "all" then
		return true
	end
	return self.owner
end

function Context:canShake(): boolean
	local definition = self.definition
	if definition.shake == "all" then
		return true
	end
	if definition.shake == false or definition.camera == false or definition.camera == "none" then
		return false
	end
	return self.owner or definition.camera == "all"
end

function Context:shake(power: number | string, duration: number?, roughness: number?)
	if not self:canShake() then
		return nil
	end
	local handle = Camera.shake(power, duration, roughness)
	return handle
end

function Context:rumble(power: number | string, roughness: number?)
	if not self:canShake() then
		return nil
	end
	local handle = Camera.rumble(power, roughness)
	self.scope:add(handle)
	return handle
end

function Context:camera(target: Target, time: number?, style: any?, direction: any?): Tween?
	if not self:canUseCamera() then
		return nil
	end
	Camera.take(self)
	local cframe = Util.toCFrame(target, Camera.cframe())
	return Camera.tween(self, { CFrame = cframe }, time, style, direction)
end

function Context:lookAt(target: Target, from: Target?, time: number?, style: any?, direction: any?): Tween?
	local focus = Util.toCFrame(target)
	if not focus then
		return nil
	end
	local eye = Util.toCFrame(from) or Camera.cframe()
	return self:camera(CFrame.lookAt(eye.Position, focus.Position), time, style, direction)
end

function Context:orbit(distance: number, height: number?, angle: number?): CFrame
	local base = self:origin()
	local rotation = CFrame.Angles(0, math.rad(angle or 0), 0)
	local eye = (base * rotation * CFrame.new(0, height or 2, -distance)).Position
	return CFrame.lookAt(eye, base.Position + Vector3.new(0, (height or 2) * 0.5, 0))
end

function Context:follow(callback: (dt: number) -> CFrame?)
	if not self:canUseCamera() then
		return nil
	end
	Camera.take(self)
	followCount += 1
	local key = "AnojFXFollow" .. followCount
	RunService:BindToRenderStep(key, Enum.RenderPriority.Camera.Value + 1, function(dt)
		if Camera.owner() ~= self then
			return
		end
		local ok, result = pcall(callback, dt)
		if ok and typeof(result) == "CFrame" then
			workspace.CurrentCamera.CFrame = result
		end
	end)
	local stop = function()
		RunService:UnbindFromRenderStep(key)
	end
	self.scope:add(stop)
	return stop
end

function Context:fov(value: number, time: number?, style: any?, direction: any?): Tween?
	if not self:canUseCamera() then
		return nil
	end
	Camera.take(self, false)
	return Camera.tween(self, { FieldOfView = math.clamp(value, 1, 120) }, time, style, direction)
end

function Context:releaseCamera(time: number?)
	Camera.release(self, time)
end

function Context:flash(options: { [string]: any }?)
	if not self:canUseScreen() then
		return nil
	end
	return Screen.flash(self.scope, options)
end

function Context:tint(color: Color3, options: { [string]: any }?)
	if not self:canUseScreen() then
		return nil
	end
	return Screen.tint(self.scope, color, options)
end

function Context:blur(size: number, options: { [string]: any }?)
	if not self:canUseScreen() then
		return nil
	end
	return Screen.blur(self.scope, size, options)
end

function Context:impact(targets: { Instance }?, options: { [string]: any }?)
	if not self:canUseScreen() then
		return nil
	end
	return Screen.impact(self.scope, targets or { self.character }, options)
end

function Context:bars(options: { [string]: any }?)
	if not self:canUseScreen() then
		return nil
	end
	return Screen.bars(self.scope, options)
end

function Context:vignette(color: Color3?, options: { [string]: any }?)
	if not self:canUseScreen() then
		return nil
	end
	return Screen.vignette(self.scope, color, options)
end

function Context:finish()
	if self._handle then
		self._handle:stop()
	end
end

function Context:_guard(callback, ...)
	local ok, problem = xpcall(callback, debug.traceback, ...)
	if not ok and self:isAlive() then
		warn(string.format("[AnojFX] effect '%s' error: %s", self.name, tostring(problem)))
	end
end

Context.localPlayer = function()
	return Players.LocalPlayer
end

return Context
