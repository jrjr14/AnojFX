local Players = game:GetService("Players")

local Util = require(script.Parent.Util)

local Net = {}

local REMOTE_NAME = "AnojFXNet"
local MAX_DEPTH = 3
local MAX_KEYS = 32
local MAX_STRING = 200
local BUCKET_SIZE = 20
local BUCKET_REFILL = 10
local MAX_AGE = 5

local ALLOWED = {
	boolean = true,
	Vector2 = true,
	Color3 = true,
	EnumItem = true,
	Instance = true,
	UDim2 = true,
	BrickColor = true,
	NumberRange = true,
	NumberSequence = true,
	ColorSequence = true,
}

local remote: RemoteEvent? = nil
local queue = {}
local buckets = {}
local source = nil

Net.rangeMargin = 100

local function mark(params)
	params.hasCharacter = if typeof(params.character) == "Instance" then true else nil
	return params
end

function Net.recipients(definition, owner: Player?, params, exclude: Player?): { Player }
	local list = {}
	local range = if definition and type(definition.range) == "number" then definition.range else 600
	local origin = if range ~= math.huge then Util.origin(owner, params) else nil
	for _, player in Players:GetPlayers() do
		if player ~= exclude then
			local include = true
			if origin and player ~= owner then
				local character = player.Character
				if character and (character:GetPivot().Position - origin.Position).Magnitude > range + Net.rangeMargin then
					include = false
				end
			end
			if include then
				table.insert(list, player)
			end
		end
	end
	return list
end

local function finite(value: number): boolean
	return value == value and math.abs(value) ~= math.huge
end

local function sanitize(value: any, depth: number): any
	local kind = typeof(value)
	if kind == "number" then
		return if finite(value) then value else nil
	elseif kind == "string" then
		return string.sub(value, 1, MAX_STRING)
	elseif kind == "Vector3" then
		return if finite(value.X) and finite(value.Y) and finite(value.Z) then value else nil
	elseif kind == "CFrame" then
		local position = value.Position
		return if finite(position.X) and finite(position.Y) and finite(position.Z) then value else nil
	elseif kind == "table" then
		if depth >= MAX_DEPTH then
			return nil
		end
		local result = {}
		local count = 0
		for key, item in value do
			count += 1
			if count > MAX_KEYS then
				break
			end
			local keyKind = type(key)
			if keyKind == "string" or (keyKind == "number" and finite(key)) then
				result[key] = sanitize(item, depth + 1)
			end
		end
		return result
	elseif ALLOWED[kind] then
		return value
	end
	return nil
end

local function stamp(sent: any): number
	local now = workspace:GetServerTimeNow()
	if type(sent) ~= "number" or sent ~= sent then
		return now
	end
	return math.clamp(sent, now - MAX_AGE, now)
end

local function allow(player: Player): boolean
	local now = os.clock()
	local bucket = buckets[player]
	if not bucket then
		bucket = { tokens = BUCKET_SIZE, last = now }
		buckets[player] = bucket
	end
	bucket.tokens = math.min(BUCKET_SIZE, bucket.tokens + (now - bucket.last) * BUCKET_REFILL)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function Net.server(runner, root: Instance)
	source = runner
	local existing = root:FindFirstChild(REMOTE_NAME)
	if existing and existing:IsA("RemoteEvent") then
		remote = existing
	else
		local created = Instance.new("RemoteEvent")
		created.Name = REMOTE_NAME
		created.Parent = root
		remote = created
	end

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)

	local event = remote :: RemoteEvent
	event.OnServerEvent:Connect(function(player, name, params)
		if type(name) ~= "string" or not allow(player) then
			return
		end
		local definition = runner.registry[name]
		if not definition or definition.replicate ~= true then
			return
		end
		if not runner.ready(definition, player, 0.05) then
			return
		end
		local clean = sanitize(params, 0)
		if type(clean) ~= "table" then
			clean = {}
		end
		local character = clean.character
		if character ~= nil then
			if typeof(character) ~= "Instance" then
				clean.character = nil
			elseif character ~= player.Character and definition.allowCharacter ~= true then
				return
			end
		end
		clean.sent = stamp(clean.sent)
		mark(clean)
		if type(definition.validate) == "function" then
			local ok, allowed = pcall(definition.validate, player, clean)
			if not ok then
				warn(string.format("[AnojFX] validate in effect '%s' error: %s", name, tostring(allowed)))
				return
			end
			if allowed == false then
				return
			end
		end
		if type(definition.server) == "function" then
			task.spawn(function()
				local ok, problem = xpcall(definition.server, debug.traceback, player, clean)
				if not ok then
					warn(string.format("[AnojFX] server in effect '%s' error: %s", name, tostring(problem)))
				end
			end)
		end
		for _, other in Net.recipients(definition, player, clean, player) do
			event:FireClient(other, name, player, clean)
		end
	end)
end

function Net.client(runner, root: Instance)
	task.spawn(function()
		local found = root:WaitForChild(REMOTE_NAME, 30)
		if not found or not found:IsA("RemoteEvent") then
			warn("[AnojFX] RemoteEvent AnojFXNet not found. Make sure AnojFX.start() is also called on the server.")
			return
		end
		remote = found
		found.OnClientEvent:Connect(function(name, player, params)
			local definition = runner.registry[name]
			if not definition then
				return
			end
			runner.run(definition, player, if type(params) == "table" then params else {}, player == Players.LocalPlayer)
		end)
		local pending = queue
		queue = {}
		for _, item in pending do
			found:FireServer(item[1], item[2])
		end
	end)
end

function Net.request(name: string, params)
	local payload = if type(params) == "table" then table.clone(params) else {}
	payload.sent = workspace:GetServerTimeNow()
	if remote then
		remote:FireServer(name, payload)
	else
		table.insert(queue, { name, payload })
	end
end

function Net.broadcast(name: string, player: Player?, params, targets: { Player }?)
	if not remote then
		warn("[AnojFX] call AnojFX.start() on the server before AnojFX.play()")
		return
	end
	local clean = sanitize(params, 0) or {}
	clean.sent = workspace:GetServerTimeNow()
	mark(clean)
	local list = targets or Net.recipients(source and source.registry[name], player, clean, nil)
	for _, target in list do
		remote:FireClient(target, name, player, clean)
	end
end

Net.sanitize = sanitize
Net.mark = mark

return Net
