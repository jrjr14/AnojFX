local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Scope = require(script.Parent.Scope)
local Signal = require(script.Parent.Signal)
local Context = require(script.Parent.Context)
local Camera = require(script.Parent.Camera)
local Util = require(script.Parent.Util)
local Hooks = require(script.Parent.Hooks)

local Runner = {}
Runner.maxDelay = 1.5
Runner.maxActive = 64
Runner.count = 0
Runner.registry = {}
Runner.assetRoots = {}
Runner.active = {}
Runner.cooldowns = {}
Runner.folder = nil
Runner.Played = Signal.new()

local Handle = {}
Handle.__index = Handle

function Handle.new(definition, context)
	return setmetatable({
		name = definition.name,
		player = context.player,
		params = context.params,
		owner = context.owner,
		started = os.clock(),
		context = context,
		Finished = Signal.new(),
		_definition = definition,
		_playing = true,
	}, Handle)
end

function Handle:isPlaying(): boolean
	return self._playing
end

function Handle:wait()
	if self._playing then
		self.Finished:Wait()
	end
end

function Handle:stop()
	if not self._playing then
		return
	end
	self._playing = false
	if Runner.active[self] then
		Runner.active[self] = nil
		Runner.count -= 1
	end
	local definition = self._definition
	if type(definition.stop) == "function" then
		local ok, problem = xpcall(definition.stop, debug.traceback, self.context, self.params)
		if not ok then
			warn(string.format("[AnojFX] stop in effect '%s' error: %s", self.name, tostring(problem)))
		end
	end
	self.context.scope:destroy()
	self.Finished:Fire()
	self.Finished:Destroy()
end

Handle.Stop = Handle.stop
Handle.Destroy = Handle.stop
Handle.destroy = Handle.stop

local function folder(): Folder
	local current = Runner.folder
	if current and current.Parent then
		return current
	end
	local found = workspace:FindFirstChild("AnojFXRuntime")
	if not found then
		found = Instance.new("Folder")
		found.Name = "AnojFXRuntime"
		found.Parent = workspace
	end
	Runner.folder = found
	return found
end

local cache: { [Instance]: { [string]: Instance? } } = {}

local function search(root: Instance, name: string): Instance?
	if string.find(name, "/", 1, true) then
		local current: Instance? = root
		for part in string.gmatch(name, "[^/]+") do
			current = current and current:FindFirstChild(part)
		end
		return current
	end
	return root:FindFirstChild(name) or root:FindFirstChild(name, true)
end

local function findIn(root: Instance, name: string): Instance?
	local list = cache[root]
	if not list then
		list = {}
		cache[root] = list
		root.Destroying:Once(function()
			cache[root] = nil
		end)
	end
	local found = list[name]
	if found and found:IsDescendantOf(root) then
		return found
	end
	found = search(root, name)
	list[name] = found
	return found
end

function Runner.findAsset(definition, name: string | Instance): Instance
	if typeof(name) == "Instance" then
		return name
	end
	local roots = {}
	local assets = definition.assets
	if typeof(assets) == "Instance" then
		table.insert(roots, assets)
	elseif type(assets) == "string" then
		for _, root in Runner.assetRoots do
			local found = findIn(root, assets)
			if found then
				table.insert(roots, found)
			end
		end
	end
	if definition.module then
		local own = definition.module:FindFirstChild("Assets")
		if own then
			table.insert(roots, own)
		end
	end
	for _, root in Runner.assetRoots do
		table.insert(roots, root)
	end
	for _, root in roots do
		local found = findIn(root, name)
		if found then
			return found
		end
	end
	error(string.format("[AnojFX] asset '%s' not found for effect '%s'", tostring(name), tostring(definition.name)), 3)
end

function Runner.define(definition)
	assert(type(definition) == "table", "[AnojFX] AnojFX.effect needs a table")
	assert(type(definition.play) == "function", "[AnojFX] an effect needs a play(fx, params) function")
	return definition
end

function Runner.register(definition, fallbackName: string?, module: Instance?)
	Runner.define(definition)
	definition.name = definition.name or fallbackName
	assert(type(definition.name) == "string", "[AnojFX] an effect needs a name")
	local existing = Runner.registry[definition.name]
	if existing and existing ~= definition then
		warn(string.format("[AnojFX] effect '%s' was registered twice, the last one is used", definition.name))
	end
	definition.module = definition.module or module
	Runner.registry[definition.name] = definition
	return definition
end

function Runner.ready(definition, player: Player?, minimum: number?): boolean
	local cooldown = math.max(definition.cooldown or 0, minimum or 0)
	if cooldown <= 0 then
		return true
	end
	local key = player or "server"
	local list = Runner.cooldowns[key]
	if not list then
		list = {}
		Runner.cooldowns[key] = list
	end
	local now = os.clock()
	if (list[definition.name] or 0) > now then
		return false
	end
	list[definition.name] = now + cooldown
	return true
end

local function culled(definition, player: Player?, params, owner: boolean): boolean
	if not RunService:IsClient() then
		return false
	end
	if Hooks.has("visible") and Hooks.call("visible", player, params, definition.name, owner) == false then
		return true
	end
	if owner then
		return false
	end
	local localPlayer = Players.LocalPlayer
	if localPlayer and localPlayer:GetAttribute("AnojFXNoVFX") == true then
		return true
	end
	local range = definition.range or 600
	if range == math.huge then
		return false
	end
	local origin = Util.toCFrame(params.at)
	if not origin and typeof(params.character) == "Instance" then
		origin = Util.toCFrame(params.character)
	end
	if not origin and player and player.Character then
		origin = player.Character:GetPivot()
	end
	if not origin then
		return false
	end
	return (origin.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > range
end

local function enforceLimit(definition, player: Player?)
	local limit = definition.limit
	if not limit then
		return
	end
	local list = {}
	for handle in Runner.active do
		if handle.name == definition.name and handle.player == player then
			table.insert(list, handle)
		end
	end
	table.sort(list, function(a, b)
		return a.started < b.started
	end)
	while #list >= limit do
		table.remove(list, 1):stop()
	end
end

local function makeRoom(owner: boolean): boolean
	local maximum = Runner.maxActive
	if not maximum or maximum <= 0 or Runner.count < maximum then
		return true
	end
	if not owner then
		return false
	end
	local oldest = nil
	for handle in Runner.active do
		if not handle.owner and (oldest == nil or handle.started < oldest.started) then
			oldest = handle
		end
	end
	if not oldest then
		for handle in Runner.active do
			if oldest == nil or handle.started < oldest.started then
				oldest = handle
			end
		end
	end
	if oldest then
		oldest:stop()
	end
	return true
end

function Runner.run(definition, player: Player?, params: { [string]: any }?, owner: boolean)
	local input = params or {}
	local latency = 0
	if not owner and type(input.sent) == "number" then
		latency = math.max(0, workspace:GetServerTimeNow() - input.sent)
		if latency > (definition.maxDelay or Runner.maxDelay) then
			return nil
		end
	end
	if culled(definition, player, input, owner) then
		return nil
	end
	enforceLimit(definition, player)
	if not makeRoom(owner) then
		return nil
	end
	folder()

	local scope = Scope.new()
	local context = Context.new(Runner, definition, player, input, owner)
	context.scope = scope
	context.latency = latency
	local handle = Handle.new(definition, context)
	context._handle = handle
	Runner.active[handle] = true
	Runner.count += 1

	scope:add(function()
		Camera.release(context, definition.release or 0.5)
	end)
	scope:add(task.delay(definition.maxDuration or 60, function()
		handle:stop()
	end))

	local thread = task.spawn(function()
		local ok, problem = xpcall(definition.play, debug.traceback, context, input)
		if not ok then
			warn(string.format("[AnojFX] effect '%s' error: %s", definition.name, tostring(problem)))
			handle:stop()
			return
		end
		while scope:isAlive() do
			local remaining = context._lingerUntil - os.clock()
			if remaining <= 0 then
				break
			end
			task.wait(math.min(remaining, 0.25))
		end
		handle:stop()
	end)
	scope:add(thread)

	Runner.Played:Fire(handle)
	return handle
end

function Runner.stopAll(name: string?, player: Player?)
	for handle in table.clone(Runner.active) do
		if (name == nil or handle.name == name) and (player == nil or handle.player == player) then
			handle:stop()
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	Runner.cooldowns[player] = nil
	if player ~= Players.LocalPlayer then
		Runner.stopAll(nil, player)
	end
end)

return Runner
