--!strict
-- Punto de entrada del cliente. Solo controles, cámara e interfaz.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

print(`[DoomDriving] Cliente iniciado (v{Config.VERSION})`)
