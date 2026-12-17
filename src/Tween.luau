local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Signal = require(script.Parent.Signal)
local Util = require(script.Parent.Util)

local Tween = {}

local function spring(decay: number, frequency: number)
	return function(t: number): number
		if t >= 1 then
			return 1
		end
		return 1 - math.exp(-decay * t) * math.cos(frequency * t)
	end
end

local OUT_CURVES: { [string]: (number) -> number } = {
	Smooth = function(t)
		return t * t * (3 - 2 * t)
	end,
	Smoother = function(t)
		return t * t * t * (t * (t * 6 - 15) + 10)
	end,
	Spring = spring(6, 14),
	SoftSpring = spring(4, 8),
	HardSpring = spring(9, 24),
	Wiggle = function(t)
		if t >= 1 then
			return 1
		end
		return t + math.sin(t * math.pi * 8) * (1 - t) * 0.2
	end,
	Punch = function(t)
		if t >= 1 then
			return 0
		end
		return math.sin(t * math.pi) * (1 - t) * 2.2
	end,
	Snap = function(t)
		if t >= 1 then
			return 1
		end
		return 1 - (1 - t) ^ 6
	end,
	Steps = function(t)
		return math.floor(t * 6) / 6
	end,
}

Tween.styles = OUT_CURVES

function Tween.isCustom(style: any): boolean
	return type(style) == "string" and OUT_CURVES[style] ~= nil
end

function Tween.ease(style: string, direction: string?, t: number): number
	local out = OUT_CURVES[style]
	if not out then
		return TweenService:GetValue(t, Util.style(style), Util.direction(direction))
	end
	local mode = direction or "Out"
	if mode == "In" then
		return 1 - out(1 - t)
	elseif mode == "InOut" then
		if t < 0.5 then
			return (1 - out(1 - 2 * t)) * 0.5
		end
		return 0.5 + out(2 * t - 1) * 0.5
	end
	return out(t)
end

local function lerp(a: any, b: any, alpha: number): any
	local kind = typeof(a)
	if kind == "number" then
		return a + (b - a) * alpha
	elseif kind == "UDim" then
		return UDim.new(a.Scale + (b.Scale - a.Scale) * alpha, a.Offset + (b.Offset - a.Offset) * alpha)
	elseif kind == "boolean" then
		return if alpha >= 1 then b else a
	elseif kind == "NumberRange" then
		return NumberRange.new(a.Min + (b.Min - a.Min) * alpha, a.Max + (b.Max - a.Max) * alpha)
	end
	return a:Lerp(b, alpha)
end

Tween.lerp = lerp

local active = {}
local claims: { [Instance]: { [string]: any } } = {}
local connection: RBXScriptConnection? = nil

local Handle = {}
Handle.__index = Handle

local function finish(handle, state: Enum.PlaybackState)
	if handle.PlaybackState ~= Enum.PlaybackState.Playing and handle.PlaybackState ~= Enum.PlaybackState.Delayed then
		return
	end
	handle.PlaybackState = state
	active[handle] = nil
	local owned = claims[handle.Instance]
	if owned then
		for property in handle._from do
			if owned[property] == handle then
				owned[property] = nil
			end
		end
		if next(owned) == nil then
			claims[handle.Instance] = nil
		end
	end
	handle.Completed:Fire(state)
end

local function step()
	local now = os.clock()
	for handle in active do
		local instance = handle.Instance
		if instance.Parent == nil then
			finish(handle, Enum.PlaybackState.Cancelled)
		elseif now >= handle._start then
			if handle.PlaybackState == Enum.PlaybackState.Delayed then
				handle.PlaybackState = Enum.PlaybackState.Playing
				for property in handle._goals do
					handle._from[property] = (instance :: any)[property]
				end
			end
			local t = if handle.Time <= 0 then 1 else math.clamp((now - handle._start) / handle.Time, 0, 1)
			local alpha = Tween.ease(handle.Style, handle.Direction, t)
			for property, goal in handle._goals do
				local ok = pcall(function()
					(instance :: any)[property] = lerp(handle._from[property], goal, alpha)
				end)
				if not ok then
					handle._goals[property] = nil
				end
			end
			if t >= 1 then
				finish(handle, Enum.PlaybackState.Completed)
			end
		end
	end
	if next(active) == nil and connection then
		connection:Disconnect()
		connection = nil
	end
end

function Handle:Play()
	if active[self] then
		return
	end
	local instance = self.Instance
	local owned = claims[instance]
	if not owned then
		owned = {}
		claims[instance] = owned
	end
	for property in self._goals do
		local previous = owned[property]
		if previous and previous ~= self then
			previous._goals[property] = nil
			if next(previous._goals) == nil then
				finish(previous, Enum.PlaybackState.Cancelled)
			end
		end
		owned[property] = self
		self._from[property] = (instance :: any)[property]
	end
	self._start = os.clock() + self.Delay
	self.PlaybackState = if self.Delay > 0 then Enum.PlaybackState.Delayed else Enum.PlaybackState.Playing
	active[self] = true
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
	end
end

function Handle:Cancel()
	finish(self, Enum.PlaybackState.Cancelled)
end

function Handle:Wait()
	if self.PlaybackState == Enum.PlaybackState.Playing or self.PlaybackState == Enum.PlaybackState.Delayed then
		return self.Completed:Wait()
	end
	return self.PlaybackState
end

Handle.Destroy = Handle.Cancel
Handle.play = Handle.Play
Handle.cancel = Handle.Cancel
Handle.wait = Handle.Wait

function Tween.create(instance: Instance, time: number, goals: { [string]: any }, style: any?, direction: any?, delay: number?)
	if not Tween.isCustom(style) then
		return TweenService:Create(instance, Util.tweenInfo(time, style, direction, 0, false, delay), goals)
	end
	local direction = if typeof(direction) == "EnumItem" then (direction :: Enum.EasingDirection).Name else direction
	return setmetatable({
		Instance = instance,
		Time = time,
		Style = style,
		Direction = direction or "Out",
		Delay = delay or 0,
		PlaybackState = Enum.PlaybackState.Begin,
		Completed = Signal.new(),
		_goals = table.clone(goals),
		_from = {},
		_start = 0,
	}, Handle)
end

function Tween.play(instance: Instance, time: number, goals: { [string]: any }, style: any?, direction: any?, delay: number?)
	local tween = Tween.create(instance, time, goals, style, direction, delay)
	tween:Play()
	return tween
end

return Tween
