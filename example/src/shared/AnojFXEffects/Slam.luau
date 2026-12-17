local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnojFX = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("AnojFX"))

return AnojFX.effect({
	name = "Slam",
	replicate = true,
	cooldown = 1,
	play = function(fx, params)
		local ground = fx:ground()
		fx:crack(nil, ground, { size = 16 })
		fx:shockwave(ground, { size = 30, count = 2 })
		fx:rocks({ at = ground, count = 12, radius = 7 })
		fx:debris({ at = ground, count = 8 })
		fx:light(ground * CFrame.new(0, 2, 0), { color = Color3.fromRGB(255, 210, 150) })
		fx:shake("slam")
		fx:flash()
	end,
})
