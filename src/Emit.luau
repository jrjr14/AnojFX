local Util = require(script.Parent.Util)
local Hooks = require(script.Parent.Hooks)

local Emit = {}

local function number(instance: Instance, name: string): number?
	local value = instance:GetAttribute(name)
	if type(value) == "number" then
		return value
	end
	return nil
end

local function later(scope, delay: number, callback: () -> ())
	if delay <= 0 then
		callback()
		return
	end
	scope:add(task.delay(delay, callback))
end

local BASE_RATE = "AnojFXBaseRate"

function Emit.scaleRate(emitter: ParticleEmitter, amount: number): boolean
	local base = emitter:GetAttribute(BASE_RATE)
	if type(base) ~= "number" then
		base = emitter.Rate
		emitter:SetAttribute(BASE_RATE, base)
	end
	emitter.Rate = (base :: number) * amount
	return amount > 0
end

local function playParticle(emitter: ParticleEmitter, scope, multiplier: number, quality: number): number
	local delay = number(emitter, "EmitDelay") or 0
	local duration = number(emitter, "EmitDuration")
	local count = number(emitter, "EmitCount")
	local continuous = emitter.Enabled
	local lifetime = emitter.Lifetime.Max / math.max(emitter.TimeScale, 0.01)

	if duration or count then
		emitter.Enabled = false
	end
	if continuous and not duration and not count then
		emitter.Enabled = Emit.scaleRate(emitter, quality)
	end

	later(scope, delay, function()
		if not emitter.Parent then
			return
		end
		if duration and duration > 0 and Emit.scaleRate(emitter, quality) then
			emitter.Enabled = true
			later(scope, duration, function()
				if emitter.Parent then
					emitter.Enabled = false
				end
			end)
		end
		if multiplier <= 0 then
			return
		end
		if count and count > 0 then
			emitter:Emit(math.max(1, math.round(count * multiplier)))
		elseif not duration and not continuous then
			emitter:Emit(math.max(1, math.round(multiplier)))
		end
	end)

	if continuous and not duration and not count then
		return math.huge
	end
	return delay + (duration or 0) + lifetime
end

local function playBeam(beam: Beam, scope): number
	local delay = number(beam, "EmitDelay") or 0
	local duration = number(beam, "EmitDuration")
	local wasEnabled = beam.Enabled
	beam.Enabled = false
	later(scope, delay, function()
		if not beam.Parent then
			return
		end
		beam.Enabled = true
		if duration and duration > 0 then
			later(scope, duration, function()
				if beam.Parent then
					beam.Enabled = false
				end
			end)
		end
	end)
	if duration then
		return delay + duration
	end
	return if wasEnabled or delay > 0 then delay else 0
end

local function playToggle(instance: Instance, scope): number
	local delay = number(instance, "EmitDelay") or 0
	local duration = number(instance, "EmitDuration")
	if delay <= 0 and not duration then
		return 0
	end
	local target = instance :: any
	target.Enabled = false
	later(scope, delay, function()
		if not instance.Parent then
			return
		end
		target.Enabled = true
		if duration and duration > 0 then
			later(scope, duration, function()
				if instance.Parent then
					target.Enabled = false
				end
			end)
		end
	end)
	return delay + (duration or 0)
end

local function playSound(sound: Sound, scope): number
	local delay = number(sound, "EmitDelay") or 0
	later(scope, delay, function()
		if sound.Parent then
			sound:Play()
		end
	end)
	if sound.Looped then
		return math.huge
	end
	local length = if sound.TimeLength > 0 then sound.TimeLength else 2
	return delay + length / math.max(sound.PlaybackSpeed, 0.01)
end

function Emit.play(root: Instance, scope, multiplier: number?): number
	local longest = 0
	local quality = Hooks.amount()
	local factor = (multiplier or 1) * quality
	for _, instance in Util.each(root) do
		local finish = 0
		if instance:IsA("ParticleEmitter") then
			finish = playParticle(instance, scope, factor, quality)
		elseif instance:IsA("Beam") then
			finish = playBeam(instance, scope)
		elseif instance:IsA("Sound") then
			finish = playSound(instance, scope)
		elseif instance:IsA("Trail") then
			instance.Enabled = true
		elseif Util.isEffect(instance) then
			finish = playToggle(instance, scope)
		end
		if finish ~= math.huge then
			longest = math.max(longest, finish)
		end
	end
	return longest
end

function Emit.burst(root: Instance, count: number?, factor: number?)
	for _, emitter in Util.each(root, "ParticleEmitter") do
		local particle = emitter :: ParticleEmitter
		local amount = count or math.round((number(particle, "EmitCount") or 1) * Hooks.amount() * (factor or 1))
		if amount > 0 then
			particle:Emit(amount)
		end
	end
end

function Emit.stop(root: Instance)
	Util.setEnabled(root, false)
end

function Emit.start(root: Instance)
	local quality = Hooks.amount()
	for _, instance in Util.each(root) do
		if instance:IsA("ParticleEmitter") then
			instance.Enabled = Emit.scaleRate(instance, quality)
		elseif Util.isEffect(instance) then
			(instance :: any).Enabled = true
		end
	end
end

function Emit.clear(root: Instance)
	for _, emitter in Util.each(root, "ParticleEmitter") do
		(emitter :: ParticleEmitter):Clear()
	end
end

function Emit.lifetime(root: Instance): number
	local longest = 0
	for _, emitter in Util.each(root, "ParticleEmitter") do
		local particle = emitter :: ParticleEmitter
		longest = math.max(longest, particle.Lifetime.Max / math.max(particle.TimeScale, 0.01))
	end
	return longest
end

return Emit
