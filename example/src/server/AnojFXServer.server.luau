local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnojFX = require(ReplicatedStorage.Packages.AnojFX)

AnojFX.start({
	effects = ReplicatedStorage.AnojFXEffects,
})
