local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Bind = {}

Bind.TAG = "AnojFXBound"
Bind.PREFIX = "AnojFX_"

type Entry = { handle: any, value: any }
type Watch = { effects: { [string]: Entry }, connection: RBXScriptConnection }

local watched: { [Instance]: Watch } = {}
local runner = nil

local function attributeName(name: string): string
	assert(type(name) == "string" and string.match(name, "^[%w_]+$") ~= nil, "[AnojFX] a bound effect name may only use letters, digits and _")
	return Bind.PREFIX .. name
end

local function hasBound(model: Instance): boolean
	for key in model:GetAttributes() do
		if string.sub(key, 1, #Bind.PREFIX) == Bind.PREFIX then
			return true
		end
	end
	return false
end

function Bind.set(model: Instance, name: string, value: any?)
	model:SetAttribute(attributeName(name), if value == nil then true else value)
	CollectionService:AddTag(model, Bind.TAG)
end

function Bind.clear(model: Instance, name: string)
	model:SetAttribute(attributeName(name), nil)
	if not hasBound(model) then
		CollectionService:RemoveTag(model, Bind.TAG)
	end
end

local function stopOne(watch: Watch, name: string)
	local entry = watch.effects[name]
	if entry then
		watch.effects[name] = nil
		if entry.handle then
			entry.handle:finish()
		end
	end
end

local function refresh(model: Instance)
	local watch = watched[model]
	if not watch or not runner then
		return
	end
	local wanted = {}
	for key, value in model:GetAttributes() do
		if string.sub(key, 1, #Bind.PREFIX) == Bind.PREFIX and value ~= false then
			wanted[string.sub(key, #Bind.PREFIX + 1)] = value
		end
	end
	for name in table.clone(watch.effects) do
		if wanted[name] == nil then
			stopOne(watch, name)
		end
	end
	for name, value in wanted do
		local entry = watch.effects[name]
		local running = entry and entry.handle and entry.handle:isPlaying()
		if not entry or entry.value ~= value or (entry.handle and not running) then
			stopOne(watch, name)
			local definition = runner.registry[name]
			local handle = nil
			if definition then
				local player = Players:GetPlayerFromCharacter(model)
				handle = runner.run(definition, player, { character = model, value = value }, player ~= nil and player == Players.LocalPlayer, true)
			end
			watch.effects[name] = { handle = handle, value = value }
		end
	end
end

local function watch(model: Instance)
	if watched[model] then
		return
	end
	watched[model] = {
		effects = {},
		connection = model.AttributeChanged:Connect(function(key)
			if string.sub(key, 1, #Bind.PREFIX) == Bind.PREFIX then
				refresh(model)
			end
		end),
	}
	refresh(model)
end

local function unwatch(model: Instance)
	local entry = watched[model]
	if not entry then
		return
	end
	watched[model] = nil
	entry.connection:Disconnect()
	for name in table.clone(entry.effects) do
		stopOne(entry, name)
	end
end

function Bind.refreshAll()
	for model, entry in watched do
		for name, effect in table.clone(entry.effects) do
			if effect.handle == nil then
				entry.effects[name] = nil
			end
		end
		refresh(model)
	end
end

function Bind.start(source)
	if runner then
		return
	end
	runner = source
	CollectionService:GetInstanceAddedSignal(Bind.TAG):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(Bind.TAG):Connect(unwatch)
	for _, model in CollectionService:GetTagged(Bind.TAG) do
		task.spawn(watch, model)
	end
end

function Bind.active(model: Instance): { string }
	local names = {}
	local entry = watched[model]
	if entry then
		for name, effect in entry.effects do
			if effect.handle then
				table.insert(names, name)
			end
		end
	end
	table.sort(names)
	return names
end

return Bind
