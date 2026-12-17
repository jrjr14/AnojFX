local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Util = require(script.Parent.Util)
local Hooks = require(script.Parent.Hooks)

local Camera = {}

Camera.presets = {
	bump = { power = 2.5, roughness = 4, duration = 0.1, fadeOut = 0.75 },
	hit = { power = 4, roughness = 18, duration = 0.05, fadeOut = 0.35 },
	explosion = { power = 5, roughness = 10, duration = 0.05, fadeOut = 1.5 },
	slam = { power = 8, roughness = 12, duration = 0.1, fadeOut = 1 },
	earthquake = { power = 0.6, roughness = 3.5, fadeIn = 2, fadeOut = 10 },
	vibration = { power = 0.4, roughness = 20, fadeIn = 2, fadeOut = 2 },
	rumble = { power = 1.5, roughness = 5, fadeIn = 0.4, fadeOut = 1 },
	handheld = { power = 1, roughness = 0.25, fadeIn = 5, fadeOut = 10 },
}

local POSITION_INFLUENCE = 0.15
local ROTATION_INFLUENCE = 1

local shakes = {}
local applied = CFrame.identity
local bound = false

local controller = nil
local saved = nil
local returning = nil

local function now(): number
	return os.clock()
end

local function camera(): Camera
	return workspace.CurrentCamera
end

local function shakeScale(): number
	return Hooks.shakeScale(Players.LocalPlayer)
end

local function strength(shake, time: number): number
	local elapsed = time - shake.start
	local fadeIn = if shake.fadeIn > 0 then math.clamp(elapsed / shake.fadeIn, 0, 1) else 1
	local releaseAt = shake.releasedAt
	if not releaseAt and shake.duration then
		releaseAt = shake.start + shake.fadeIn + shake.duration
	end
	if releaseAt and time >= releaseAt then
		if shake.fadeOut <= 0 then
			return 0
		end
		local fadeOut = 1 - (time - releaseAt) / shake.fadeOut
		return math.max(fadeOut, 0) * fadeIn
	end
	return fadeIn
end

local function offset(time: number): CFrame
	local x, y, z = 0, 0, 0
	local index = 1
	while index <= #shakes do
		local shake = shakes[index]
		local amount = strength(shake, time)
		if amount <= 0 and (shake.releasedAt or shake.duration) and time > shake.start + shake.fadeIn then
			table.remove(shakes, index)
		else
			shake.tick += (time - shake.last) * shake.roughness
			shake.last = time
			local power = shake.power * amount
			x += math.noise(shake.tick, shake.seed) * power
			y += math.noise(shake.seed, shake.tick) * power
			z += math.noise(shake.tick, shake.tick, shake.seed) * power
			index += 1
		end
	end
	if x == 0 and y == 0 and z == 0 then
		return CFrame.identity
	end
	local position = Vector3.new(x, y, z) * POSITION_INFLUENCE
	local rotation = Vector3.new(x, y, z) * math.rad(ROTATION_INFLUENCE)
	return CFrame.new(position) * CFrame.Angles(rotation.Y, rotation.X, rotation.Z)
end

local function unbind()
	if not bound then
		return
	end
	bound = false
	RunService:UnbindFromRenderStep("AnojFXShakeUndo")
	RunService:UnbindFromRenderStep("AnojFXShakeApply")
	if applied ~= CFrame.identity then
		local current = camera()
		current.CFrame = current.CFrame * applied:Inverse()
		applied = CFrame.identity
	end
end

local function bind()
	if bound then
		return
	end
	bound = true
	RunService:BindToRenderStep("AnojFXShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
		if applied ~= CFrame.identity then
			local current = camera()
			current.CFrame = current.CFrame * applied:Inverse()
			applied = CFrame.identity
		end
	end)
	RunService:BindToRenderStep("AnojFXShakeApply", Enum.RenderPriority.Last.Value, function()
		if #shakes == 0 then
			task.defer(function()
				if #shakes == 0 then
					unbind()
				end
			end)
			return
		end
		local current = camera()
		local scale = shakeScale()
		local nextOffset = if scale <= 0 then CFrame.identity else CFrame.identity:Lerp(offset(now()), scale)
		current.CFrame = current.CFrame * nextOffset
		applied = nextOffset
	end)
end

local function resolve(power, duration, roughness, options)
	local preset = nil
	if type(power) == "string" then
		preset = Camera.presets[power]
		if not preset then
			warn("[AnojFX] unknown shake preset:", power)
			preset = Camera.presets.bump
		end
	end
	options = options or {}
	local base = preset or {}
	return {
		power = if preset then base.power * (type(duration) == "number" and duration or 1) else power,
		roughness = options.roughness or roughness or base.roughness or 10,
		fadeIn = options.fadeIn or base.fadeIn or 0,
		fadeOut = options.fadeOut or base.fadeOut or 0.5,
		duration = if preset then base.duration else duration,
	}
end

function Camera.shake(power: number | string, duration: number?, roughness: number?, options: { [string]: any }?)
	local config = resolve(power, duration, roughness, options)
	local time = now()
	local shake = {
		power = config.power,
		roughness = config.roughness,
		fadeIn = config.fadeIn,
		fadeOut = config.fadeOut,
		duration = config.duration,
		start = time,
		last = time,
		tick = Util.range(0, 1000),
		seed = Util.range(0, 1000),
		releasedAt = nil,
	}
	if not shake.duration then
		shake.duration = 0
	end
	table.insert(shakes, shake)
	bind()
	local handle = {}
	function handle.stop(_, fadeOut: number?)
		if fadeOut then
			shake.fadeOut = fadeOut
		end
		shake.releasedAt = math.min(shake.releasedAt or math.huge, now())
	end
	handle.Destroy = handle.stop
	return handle
end

function Camera.rumble(power: number | string, roughness: number?, options: { [string]: any }?)
	local config = resolve(power, nil, roughness, options)
	if type(power) == "string" then
		config.duration = nil
	end
	local time = now()
	local shake = {
		power = config.power,
		roughness = config.roughness,
		fadeIn = config.fadeIn,
		fadeOut = config.fadeOut,
		duration = nil,
		start = time,
		last = time,
		tick = Util.range(0, 1000),
		seed = Util.range(0, 1000),
		releasedAt = nil,
	}
	table.insert(shakes, shake)
	bind()
	local handle = {}
	function handle.stop(_, fadeOut: number?)
		if fadeOut then
			shake.fadeOut = fadeOut
		end
		if not shake.releasedAt then
			shake.releasedAt = now()
		end
	end
	handle.Destroy = handle.stop
	return handle
end

function Camera.stopShakes(fadeOut: number?)
	local time = now()
	for _, shake in shakes do
		if fadeOut then
			shake.fadeOut = fadeOut
		end
		shake.releasedAt = shake.releasedAt or time
	end
end

function Camera.owner()
	return controller
end

function Camera.take(owner, scriptable: boolean?)
	local current = camera()
	if returning then
		returning.tween:Cancel()
		saved = saved or returning.state
		returning = nil
	end
	if not saved then
		saved = {
			cameraType = current.CameraType,
			subject = current.CameraSubject,
			cframe = current.CFrame,
			fieldOfView = current.FieldOfView,
		}
	end
	controller = owner
	if scriptable ~= false and current.CameraType ~= Enum.CameraType.Scriptable then
		current.CameraType = Enum.CameraType.Scriptable
	end
end

function Camera.tween(owner, goals: { [string]: any }, time: number?, style, direction): Tween?
	if controller ~= owner then
		return nil
	end
	local current = camera()
	if not time or time <= 0 then
		for property, value in goals do
			(current :: any)[property] = value
		end
		return nil
	end
	local tween = TweenService:Create(current, Util.tweenInfo(time, style, direction), goals)
	tween:Play()
	return tween
end

function Camera.release(owner, time: number?)
	if controller ~= owner or not saved then
		return
	end
	local state = saved
	local current = camera()
	controller = nil
	saved = nil
	local duration = time or 0.5
	local wasScriptable = state.cameraType == Enum.CameraType.Scriptable
	local function finish()
		current.FieldOfView = state.fieldOfView
		current.CameraType = state.cameraType
		if state.subject and state.subject.Parent then
			current.CameraSubject = state.subject
		end
		returning = nil
	end
	if duration <= 0 then
		if wasScriptable then
			current.CFrame = state.cframe
		end
		finish()
		return
	end
	local goals: { [string]: any } = { FieldOfView = state.fieldOfView }
	if current.CameraType == Enum.CameraType.Scriptable then
		goals.CFrame = state.cframe
	end
	local tween = TweenService:Create(current, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), goals)
	local entry = { tween = tween, state = state }
	returning = entry
	tween.Completed:Once(function(status)
		if status == Enum.PlaybackState.Completed and returning == entry then
			finish()
		end
	end)
	tween:Play()
end

function Camera.cframe(): CFrame
	return camera().CFrame
end

local locks: { [string]: boolean } = {}

function Camera.locked(): boolean
	return next(locks) ~= nil
end

function Camera.settle()
	if controller then
		Camera.release(controller, 0)
	end
	local entry = returning
	if entry then
		returning = nil
		entry.tween:Cancel()
		local state = entry.state
		local current = camera()
		current.FieldOfView = state.fieldOfView
		current.CameraType = state.cameraType
		if state.subject and state.subject.Parent then
			current.CameraSubject = state.subject
		end
	end
end

function Camera.lock(reason: string): () -> ()
	assert(type(reason) == "string", "[AnojFX] Camera.lock needs a reason string")
	locks[reason] = true
	Camera.settle()
	return function()
		Camera.unlock(reason)
	end
end

function Camera.unlock(reason: string)
	locks[reason] = nil
end

return Camera
