--!strict
-- Punto de entrada del cliente. Solo controles, cámara e interfaz.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Drive = require(script.Drive)
local Phone = require(script.Phone)

print(`[DoomDriving] Cliente iniciado (v{Config.VERSION})`)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
player.CameraMode = Enum.CameraMode.LockFirstPerson

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- saltar te saca del coche
end
if player.Character then
	task.spawn(onCharacter, player.Character)
end
player.CharacterAdded:Connect(onCharacter)

Drive.start()
local setPhoneRaised = Phone.start(playerGui)
if Config.PHONE_BENCH then
	task.spawn(require(script.ClipBench) :: any, playerGui, setPhoneRaised)
end
if Config.LANE_INPUT_DEMO then
	require(script.LaneInputDemo)(playerGui)
end

-- Avisos del servidor (checkpoints, meta, respawn). Solo se muestran.
local hud = Instance.new("ScreenGui")
hud.Name = "RaceHud"
hud.ResetOnSpawn = false
local message = Instance.new("TextLabel")
message.AnchorPoint = Vector2.new(0.5, 0)
message.Position = UDim2.fromScale(0.5, 0.08)
message.Size = UDim2.fromScale(0.5, 0.07)
message.BackgroundTransparency = 1
message.Font = Enum.Font.GothamBold
message.TextColor3 = Color3.new(1, 1, 1)
message.TextStrokeTransparency = 0.4
message.TextScaled = true
message.Text = ""
message.Parent = hud
hud.Parent = playerGui

local shown = 0
local function show(text: string)
	shown += 1
	local mine = shown
	message.Text = text
	task.delay(2.5, function()
		if shown == mine then
			message.Text = ""
		end
	end)
end

local raceEvent = ReplicatedStorage:WaitForChild("RaceEvent") :: RemoteEvent
raceEvent.OnClientEvent:Connect(function(kind: string, a: number, b: number?)
	if kind == "Checkpoint" then
		show(`Checkpoint {a}/{b}`)
	elseif kind == "Finish" then
		show(string.format("¡Meta! %.1f s", a))
	elseif kind == "Respawn" then
		show(if a == 0 then "¡Arranca! F = móvil" else `De vuelta al checkpoint {a}`)
	end
end)
