local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Util = require(script.Parent.Util)

local Screen = {}

local function tween(instance: Instance, time: number, goals, style, direction): Tween?
	if time <= 0 then
		for property, value in goals do
			(instance :: any)[property] = value
		end
		return nil
	end
	local created = TweenService:Create(instance, Util.tweenInfo(time, style, direction), goals)
	created:Play()
	return created
end

local function pulse(scope, instance: Instance, peak, rest, fadeIn: number, hold: number, fadeOut: number)
	scope:add(instance)
	tween(instance, fadeIn, peak, "Quad", "Out")
	scope:add(task.delay(fadeIn + hold, function()
		tween(instance, fadeOut, rest, "Quad", "Out")
		task.wait(fadeOut)
		scope:remove(instance)
	end))
	return instance
end

local function playerGui(): PlayerGui?
	local player = Players.LocalPlayer
	return player and player:FindFirstChildOfClass("PlayerGui")
end

local function overlay(scope, name: string, order: number): ScreenGui?
	local gui = playerGui()
	if not gui then
		return nil
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = name
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = order
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = gui
	scope:add(screen)
	return screen
end

function Screen.flash(scope, options: { [string]: any }?)
	options = options or {}
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "AnojFXFlash"
	effect.Brightness = 0
	effect.Contrast = 0
	effect.Saturation = 0
	effect.TintColor = Color3.new(1, 1, 1)
	effect.Parent = Lighting
	return pulse(scope, effect, {
		Brightness = options.brightness or 1,
		Contrast = options.contrast or 1,
		Saturation = options.saturation or 0,
		TintColor = options.color or Color3.new(1, 1, 1),
	}, {
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
		TintColor = Color3.new(1, 1, 1),
	}, options.fadeIn or 0, options.time or 0.08, options.fadeOut or 0.15)
end

function Screen.tint(scope, color: Color3, options: { [string]: any }?)
	options = options or {}
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "AnojFXTint"
	effect.TintColor = Color3.new(1, 1, 1)
	effect.Parent = Lighting
	return pulse(scope, effect, {
		TintColor = color,
		Brightness = options.brightness or 0,
		Contrast = options.contrast or 0,
		Saturation = options.saturation or 0,
	}, {
		TintColor = Color3.new(1, 1, 1),
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
	}, options.fadeIn or 0.2, options.time or 1, options.fadeOut or 0.4)
end

function Screen.blur(scope, size: number, options: { [string]: any }?)
	options = options or {}
	local effect = Instance.new("BlurEffect")
	effect.Name = "AnojFXBlur"
	effect.Size = 0
	effect.Parent = Lighting
	return pulse(scope, effect, { Size = size }, { Size = 0 }, options.fadeIn or 0.1, options.time or 0.3, options.fadeOut or 0.3)
end

function Screen.impact(scope, targets: { Instance }?, options: { [string]: any }?)
	options = options or {}
	local frames = options.frames or 2
	local speed = options.speed or 0.06
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = "AnojFXImpact"
	effect.Parent = Lighting
	scope:add(effect)
	local highlights = {}
	for _, target in targets or {} do
		if target:IsA("Model") or target:IsA("BasePart") then
			local highlight = Instance.new("Highlight")
			highlight.Name = "AnojFXImpact"
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.FillTransparency = 0
			highlight.OutlineTransparency = 0
			highlight.Parent = target
			scope:add(highlight)
			table.insert(highlights, highlight)
		end
	end
	local thread = task.spawn(function()
		for index = 1, frames do
			local dark = index % 2 == 1
			effect.Brightness = if dark then -1 else 1
			effect.Contrast = if dark then 100 else -100
			effect.Saturation = -1
			for _, highlight in highlights do
				highlight.FillColor = if dark then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
				highlight.OutlineColor = if dark then Color3.new(0, 0, 0) else Color3.new(1, 1, 1)
			end
			task.wait(speed)
		end
		scope:remove(effect)
		for _, highlight in highlights do
			scope:remove(highlight)
		end
	end)
	scope:add(thread)
	return thread
end

function Screen.bars(scope, options: { [string]: any }?)
	options = options or {}
	local screen = overlay(scope, "AnojFXBars", options.order or 50)
	if not screen then
		return nil
	end
	local size = options.size or 0.12
	local time = options.time or 0.6
	local color = options.color or Color3.new(0, 0, 0)
	local function bar(anchor: number)
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.AnchorPoint = Vector2.new(0.5, anchor)
		frame.Size = UDim2.fromScale(1, size)
		frame.Position = UDim2.fromScale(0.5, if anchor == 0 then -size else 1 + size)
		frame.Parent = screen
		tween(frame, time, { Position = UDim2.fromScale(0.5, anchor) }, "Quad", "Out")
		return frame
	end
	local top = bar(0)
	local bottom = bar(1)
	local handle = {}
	function handle.hide(_, hideTime: number?)
		local duration = hideTime or time
		tween(top, duration, { Position = UDim2.fromScale(0.5, -size) }, "Quad", "In")
		tween(bottom, duration, { Position = UDim2.fromScale(0.5, 1 + size) }, "Quad", "In")
		scope:add(task.delay(duration, function()
			scope:remove(screen)
		end))
	end
	handle.Destroy = function()
		scope:remove(screen)
	end
	return handle
end

function Screen.vignette(scope, color: Color3?, options: { [string]: any }?)
	options = options or {}
	local screen = overlay(scope, "AnojFXVignette", options.order or 40)
	if not screen then
		return nil
	end
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color or Color3.fromRGB(120, 0, 0)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = screen
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.85),
		NumberSequenceKeypoint.new(0.75, 0.85),
		NumberSequenceKeypoint.new(1, 0),
	})
	gradient.Parent = frame
	local copy = frame:Clone()
	copy.Parent = screen
	copy:FindFirstChildOfClass("UIGradient").Rotation = 90
	local strength = options.strength or 0.3
	for _, item in { frame, copy } do
		tween(item, options.fadeIn or 0.05, { BackgroundTransparency = strength }, "Quad", "Out")
	end
	scope:add(task.delay((options.fadeIn or 0.05) + (options.time or 0.1), function()
		local fadeOut = options.fadeOut or 0.3
		for _, item in { frame, copy } do
			tween(item, fadeOut, { BackgroundTransparency = 1 }, "Sine", "InOut")
		end
		task.wait(fadeOut)
		scope:remove(screen)
	end))
	return screen
end

return Screen
