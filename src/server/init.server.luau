--!strict
-- Punto de entrada del servidor. Aquí se decide todo lo importante (daño, puntos, guardado).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Race = require(script.Race)
local Track = require(script.Track)

print(`[DoomDriving] Servidor iniciado (v{Config.VERSION})`)

Race.start(Track.build())
