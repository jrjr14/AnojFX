local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local Runner = require(script.Runner)
local Net = require(script.Net)
local Hooks = require(script.Hooks)
local Pool = require(script.Pool)
local Bind = require(script.Bind)
local Types = require(script.Types)

export type Target = Types.Target
export type Params = Types.Params
export type Context = Types.Context
export type Definition = Types.Definition
export type Handle = Types.Handle
export type StartOptions = Types.StartOptions
export type MotionHandle = Types.MotionHandle
export type ShakeHandle = Types.ShakeHandle

local AnojFX = {}

AnojFX.version = "0.4.0"
AnojFX.Pool = Pool

AnojFX.Scope = require(script.Scope)
AnojFX.Signal = require(script.Signal)
AnojFX.Util = require(script.Util)
AnojFX.Emit = require(script.Emit)
AnojFX.Camera = require(script.Camera)
AnojFX.Screen = require(script.Screen)
AnojFX.Tween = require(script.Tween)
AnojFX.Curve = require(script.Curve)
AnojFX.Motion = require(script.Motion)
AnojFX.tween = AnojFX.Tween.play

AnojFX.isServer = RunService:IsServer()
AnojFX.isClient = RunService:IsClient()
AnojFX.Played = Runner.Played

local started = false

local function loadModule(module: ModuleScript)
	local ok, result = pcall(require, module)
	if not ok then
		warn(string.format("[AnojFX] failed to load effect '%s': %s", module:GetFullName(), tostring(result)))
		return
	end
	if type(result) == "table" and type(result.play) == "function" then
		Runner.register(result, module.Name, module)
	end
end

local function scan(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("ModuleScript") then
			loadModule(child)
		elseif child:IsA("Folder") then
			scan(child)
		end
	end
end

function AnojFX.effect(definition: Definition): Definition
	return Runner.define(definition)
end

function AnojFX.addEffect(definition: Definition)
	Runner.register(definition)
	if started and AnojFX.isClient then
		Bind.refreshAll()
	end
	return AnojFX
end

function AnojFX.addEffects(container: Instance)
	assert(typeof(container) == "Instance", "[AnojFX] addEffects needs a Folder of ModuleScripts")
	if container:IsA("ModuleScript") then
		loadModule(container)
	else
		scan(container)
	end
	if started and AnojFX.isClient then
		Bind.refreshAll()
	end
	return AnojFX
end

function AnojFX.addAssets(container: Instance)
	assert(typeof(container) == "Instance", "[AnojFX] addAssets needs an asset Folder")
	if not table.find(Runner.assetRoots, container) then
		table.insert(Runner.assetRoots, container)
	end
	return AnojFX
end

local function configure(options: StartOptions)
	Hooks.set(options)
	if type(options.maxDelay) == "number" then
		Runner.maxDelay = options.maxDelay
	end
	if type(options.maxActive) == "number" then
		Runner.maxActive = options.maxActive
	end
	if type(options.poolSize) == "number" then
		Pool.limit = options.poolSize
	end
end

function AnojFX.hooks(options: StartOptions)
	configure(options)
	return AnojFX
end

function AnojFX.lockCamera(reason: string): () -> ()
	return AnojFX.Camera.lock(reason)
end

function AnojFX.bind(model: Instance, name: string, value: any?)
	Bind.set(model, name, value)
end

function AnojFX.unbind(model: Instance, name: string)
	Bind.clear(model, name)
end

function AnojFX.bound(model: Instance): { string }
	return Bind.active(model)
end

function AnojFX.start(options: StartOptions?)
	if options then
		configure(options)
		if options.assets then
			AnojFX.addAssets(options.assets)
		end
		if options.effects then
			AnojFX.addEffects(options.effects)
		end
	end
	if started then
		return AnojFX
	end
	started = true
	if AnojFX.isServer then
		Net.server(Runner, script)
	else
		Net.client(Runner, script)
		Bind.start(Runner)
		if not (options and options.motion == false) then
			AnojFX.Motion.start()
		end
	end
	return AnojFX
end

function AnojFX.play(name: string, params: Params?): Handle?
	local definition = Runner.registry[name]
	if not definition then
		warn(string.format("[AnojFX] effect '%s' is not registered", tostring(name)))
		return nil
	end
	local input = params or {}

	if AnojFX.isServer then
		local targets = input.targets
		local owner = input.player
		local copy = table.clone(input)
		copy.targets = nil
		copy.player = nil
		Net.broadcast(name, owner, copy, targets)
		return nil
	end

	local player = Players.LocalPlayer
	if not Runner.ready(definition, player) then
		return nil
	end
	local handle = Runner.run(definition, player, input, true)
	if definition.replicate == true and started then
		Net.request(name, input)
	end
	return handle
end

function AnojFX.preview(name: string, params: Params?): Handle?
	local definition = Runner.registry[name]
	if not definition then
		warn(string.format("[AnojFX] effect '%s' is not registered", tostring(name)))
		return nil
	end
	return Runner.run(definition, Players.LocalPlayer, params or {}, true)
end

function AnojFX.stop(name: string?, player: Player?)
	Runner.stopAll(name, player)
end

function AnojFX.get(name: string): Definition?
	return Runner.registry[name]
end

function AnojFX.list(): { string }
	local names = {}
	for name in Runner.registry do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

function AnojFX.playing(name: string?): { Handle }
	local list = {}
	for handle in Runner.active do
		if name == nil or handle.name == name then
			table.insert(list, handle)
		end
	end
	return list
end

function AnojFX.asset(name: string): Instance
	return Runner.findAsset({ name = "AnojFX" }, name)
end

function AnojFX.preload(names: { string }?)
	local list = {}
	local wanted = names or AnojFX.list()
	for _, name in wanted do
		local definition = Runner.registry[name]
		if definition then
			if typeof(definition.assets) == "Instance" then
				table.insert(list, definition.assets)
			end
			if definition.module and definition.module:FindFirstChild("Assets") then
				table.insert(list, definition.module.Assets)
			end
		end
	end
	if #list > 0 then
		ContentProvider:PreloadAsync(list)
	end
end

function AnojFX.setEnabled(enabled: boolean)
	local player = Players.LocalPlayer
	if player then
		player:SetAttribute("AnojFXNoVFX", not enabled)
	end
end

function AnojFX.setShake(enabled: boolean)
	local player = Players.LocalPlayer
	if player then
		player:SetAttribute("AnojFXNoShake", not enabled)
	end
end

return AnojFX
