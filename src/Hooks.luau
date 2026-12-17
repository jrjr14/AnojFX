--!strict
local Hooks = {}

Hooks.KEYS = { "color", "shake", "amount", "visible", "soundGroup", "camera", "sound", "animation" }

local callbacks: { [string]: ((...any) -> any)? } = {}

function Hooks.set(options: { [string]: any }?)
	if not options then
		return
	end
	for _, key in Hooks.KEYS do
		local value = options[key]
		if value == false then
			callbacks[key] = nil
		elseif value ~= nil then
			assert(type(value) == "function", string.format("[AnojFX] hook '%s' must be a function", key))
			callbacks[key] = value
		end
	end
end

function Hooks.has(key: string): boolean
	return callbacks[key] ~= nil
end

function Hooks.call(key: string, ...: any): any
	local callback = callbacks[key]
	if not callback then
		return nil
	end
	local ok, result = pcall(callback, ...)
	if not ok then
		warn(string.format("[AnojFX] hook '%s' error: %s", key, tostring(result)))
		return nil
	end
	return result
end

function Hooks.amount(): number
	local value = Hooks.call("amount")
	if type(value) ~= "number" or value ~= value then
		return 1
	end
	return math.max(value, 0)
end

function Hooks.shakeScale(player: Player?): number
	if player and player:GetAttribute("AnojFXNoShake") == true then
		return 0
	end
	if not callbacks.shake then
		return 1
	end
	local value = Hooks.call("shake")
	if value == false then
		return 0
	elseif type(value) == "number" and value == value then
		return math.clamp(value, 0, 1)
	end
	return 1
end

function Hooks.reset()
	table.clear(callbacks)
end

return Hooks
