local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local AnojFX = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("AnojFX"))

AnojFX.addAssets(ReplicatedStorage:WaitForChild("AnojFXAssets"))
AnojFX.start({
	effects = ReplicatedStorage:WaitForChild("AnojFXEffects"),
})

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F then
		AnojFX.play("Slam")
	end
end)
