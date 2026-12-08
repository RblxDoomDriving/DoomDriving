--!strict
-- Punto de entrada del servidor. Aquí se decide todo lo importante (daño, puntos, guardado).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local City = require(script.City)
local Data = require(script.Data)
local DevTune = require(script.DevTune)
local Monetization = require(script.Monetization)
local Run = require(script.Run)
local Shop = require(script.Shop)
local Traffic = require(script.Traffic)
local Vehicles = require(script.Vehicles)

print(`[DoomDriving] Servidor iniciado (v{Config.VERSION})`)

-- Remotes: RunEvent (servidor -> cliente), Like, Watch, Reset y BuyUpgrade (cliente -> servidor, validados)
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
for name, class in
	{
		RunEvent = "RemoteEvent",
		Like = "RemoteEvent",
		Watch = "RemoteEvent",
		Reset = "RemoteEvent",
		BuyUpgrade = "RemoteFunction",
	}
do
	local remote = Instance.new(class)
	remote.Name = name
	remote.Parent = remotes
end
remotes.Parent = ReplicatedStorage

Vehicles.start()
City.setLighting()
local layout = City.build()
Traffic.start(layout)
Run.start(layout)
Shop.start()
Monetization.start()
Data.start()
DevTune.start(function(key)
	if string.sub(key, 1, 4) == "CAR_" then
		Run.reapplyCars()
	end
end)
