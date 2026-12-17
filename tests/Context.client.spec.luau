return function(t, root)
	local Runner = require(root.Runner)
	local Hooks = require(root.Hooks)
	local Camera = require(root.Camera)
	local Players = game:GetService("Players")
	local expect = t.expect

	local counter = 0
	local function run(play: (any) -> (), params: { [string]: any }?, options: { [string]: any }?)
		counter += 1
		local definition = { name = "ClientTest" .. counter, play = play }
		for key, value in options or {} do
			definition[key] = value
		end
		Runner.register(definition)
		return Runner.run(definition, Players.LocalPlayer, params or {}, true)
	end

	local function holder(): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Transparency = 1
		part.CFrame = CFrame.new(0, 500, 0)
		part.Parent = workspace
		return part
	end

	local function registered(): string
		local sequence = Instance.new("KeyframeSequence")
		sequence.Loop = true
		for _, time in { 0, 1 } do
			local keyframe = Instance.new("Keyframe")
			keyframe.Time = time
			keyframe.Parent = sequence
		end
		return game:GetService("KeyframeSequenceProvider"):RegisterKeyframeSequence(sequence)
	end

	local function playTrack(animator: Animator): AnimationTrack
		local animation = Instance.new("Animation")
		animation.AnimationId = registered()
		local track = animator:LoadAnimation(animation)
		track.Looped = true
		track:Play(0)
		return track
	end

	local function template(): Folder
		local folder = Instance.new("Folder")
		folder.Name = "AttachTemplate"
		local attachment = Instance.new("Attachment")
		attachment.Position = Vector3.new(0, 1, 0)
		attachment.Parent = folder
		local particle = Instance.new("ParticleEmitter")
		particle.Enabled = false
		particle.Lifetime = NumberRange.new(0.1)
		particle:SetAttribute("EmitCount", 3)
		particle:SetAttribute("Accent", true)
		particle.Parent = attachment
		local highlight = Instance.new("Highlight")
		highlight:SetAttribute("FadeTime", 0.1)
		highlight.Parent = folder
		return folder
	end

	t.test("attach puts attachments and highlights on the part", function()
		local part = holder()
		local placed = nil
		local handle = run(function(fx)
			placed = fx:attach(template(), part)
		end)
		task.wait()
		expect.equal(#placed, 2)
		for _, child in placed do
			expect.equal(child.Parent, part)
		end
		handle:stop()
		expect.equal(#part:GetChildren(), 0)
		part:Destroy()
	end)

	t.test("attach applies the offset and colours accent emitters", function()
		Hooks.reset()
		Hooks.set({ color = function()
			return Color3.new(0, 1, 0)
		end })
		local part = holder()
		local placed = nil
		local handle = run(function(fx)
			placed = fx:attach(template(), part, { offset = Vector3.new(2, 0, 0) })
		end)
		task.wait()
		local attachment = placed[1]:IsA("Attachment") and placed[1] or placed[2]
		expect.near((attachment.Position - Vector3.new(2, 1, 0)).Magnitude, 0, 1e-3)
		local particle = attachment:FindFirstChildOfClass("ParticleEmitter")
		expect.equal(particle.Color.Keypoints[1].Value, Color3.new(0, 1, 0))
		handle:stop()
		part:Destroy()
		Hooks.reset()
	end)

	t.test("attach with a lifetime removes everything afterwards", function()
		local part = holder()
		run(function(fx)
			fx:attach(template(), part, { lifetime = 0.1 })
		end)
		task.wait(0.5)
		expect.equal(#part:GetChildren(), 0)
		part:Destroy()
	end)

	t.test("params.color overrides the color hook", function()
		Hooks.reset()
		Hooks.set({ color = function()
			return Color3.new(0, 1, 0)
		end })
		local seen = nil
		local handle = run(function(fx)
			seen = fx:accent()
		end, { color = Color3.new(0, 0, 1) })
		task.wait()
		expect.equal(seen, Color3.new(0, 0, 1))
		handle:stop()
		Hooks.reset()
	end)

	t.test("mark sticks to a wall facing its normal", function()
		local wall = Instance.new("Part")
		wall.Anchored = true
		wall.Size = Vector3.new(1, 20, 20)
		wall.CFrame = CFrame.new(10, 500, 0)
		wall.Parent = workspace
		local mark = nil
		local handle = run(function(fx)
			mark = fx:mark(nil, Vector3.new(5, 500, 0), Vector3.new(1, 0, 0), { time = 1 })
		end)
		task.wait()
		expect.truthy(mark)
		expect.near(mark.CFrame.UpVector:Dot(Vector3.new(-1, 0, 0)), 1, 1e-3)
		handle:stop()
		wall:Destroy()
	end)

	t.test("mark returns nil when nothing is hit", function()
		local mark = 0
		local handle = run(function(fx)
			mark = fx:mark(nil, Vector3.new(0, 5000, 0), Vector3.new(0, 1, 0))
		end)
		task.wait()
		expect.equal(mark, nil)
		handle:stop()
	end)

	t.test("the sound hook receives names", function()
		Hooks.reset()
		local seen = nil
		Hooks.set({ sound = function(name, parent)
			seen = { name, parent }
			return "played"
		end })
		local result = nil
		local handle = run(function(fx)
			result = fx:sound("Punch1")
		end)
		task.wait()
		expect.equal(result, "played")
		expect.equal(seen[1], "Punch1")
		expect.truthy(typeof(seen[2]) == "Instance")
		handle:stop()
		Hooks.reset()
	end)

	t.test("the animation hook resolves a name with its priority", function()
		local character = Players.LocalPlayer.Character
		if not character then
			error("needs a character")
		end
		Hooks.reset()
		local id = registered()
		Hooks.set({ animation = function(name)
			if name == "Wave" then
				return { id = id, priority = Enum.AnimationPriority.Action4, looped = false }
			end
			return nil
		end })
		local track = nil
		local handle = run(function(fx)
			track = fx:animation("Wave")
		end)
		task.wait()
		expect.truthy(track)
		expect.equal(track.Priority, Enum.AnimationPriority.Action4)
		expect.equal(track.Animation.AnimationId, id)
		handle:stop()
		Hooks.reset()
	end)

	t.test("hitstop pauses playing tracks and restores them", function()
		local character = Players.LocalPlayer.Character
		local animator = character and character:FindFirstChildWhichIsA("Animator", true)
		if not animator then
			error("needs a character with an Animator")
		end
		local track = playTrack(animator)
		task.wait()
		local handle = run(function(fx)
			fx:hitstop(0.15, { character })
		end)
		task.wait()
		expect.equal(track.Speed, 0)
		task.wait(0.3)
		expect.equal(track.Speed, 1)
		track:Stop(0)
		handle:stop()
	end)

	t.test("stopping an effect early ends its hitstop", function()
		local character = Players.LocalPlayer.Character
		local animator = character and character:FindFirstChildWhichIsA("Animator", true)
		if not animator then
			error("needs a character with an Animator")
		end
		local track = playTrack(animator)
		task.wait()
		local handle = run(function(fx)
			fx:hitstop(5, { character })
		end)
		task.wait()
		handle:stop()
		expect.equal(track.Speed, 1)
		track:Stop(0)
	end)

	t.test("a locked camera ignores fx:camera and a released lock allows it again", function()
		local unlock = Camera.lock("test")
		local tween = 0
		local handle = run(function(fx)
			tween = fx:camera(workspace.CurrentCamera.CFrame, 0.05)
		end)
		task.wait()
		expect.equal(tween, nil)
		handle:stop()
		unlock()
		expect.falsy(Camera.locked())
	end)

	t.test("two locks need two unlocks", function()
		local first = Camera.lock("one")
		local second = Camera.lock("two")
		first()
		expect.truthy(Camera.locked())
		second()
		expect.falsy(Camera.locked())
	end)

	t.test("lock gives the camera back at once", function()
		local camera = workspace.CurrentCamera
		local before = camera.CameraType
		local handle = run(function(fx)
			fx:camera(camera.CFrame, 0.05)
		end)
		task.wait()
		expect.equal(camera.CameraType, Enum.CameraType.Scriptable)
		local unlock = Camera.lock("test")
		expect.equal(camera.CameraType, before)
		unlock()
		handle:stop()
	end)
end
