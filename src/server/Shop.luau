--!strict
-- Tienda de mejoras con monedas del juego. El cliente solo pide "mejorar X"; precio, saldo y nivel
-- los comprueba el servidor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage.Shared.Stats)
local Data = require(script.Parent.Data)
local Run = require(script.Parent.Run)

local Shop = {}

local COOLDOWN = 0.25
local lastBuy: { [Player]: number } = {}

local function buy(player: Player, id: unknown): boolean
	if typeof(id) ~= "string" or #id > 32 then
		return false
	end
	local now = os.clock()
	if now - (lastBuy[player] or 0) < COOLDOWN then
		return false
	end
	lastBuy[player] = now
	local profile = Data.get(player)
	if not profile then
		return false
	end
	local level = profile.upgrades[id] or 0
	local cost = Stats.cost(id, level)
	if not cost or profile.coins < cost then
		return false
	end
	profile.coins -= cost
	profile.upgrades[id] = level + 1
	Data.changed(player)
	Run.refreshStats(player)
	return true
end

function Shop.start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("BuyUpgrade") :: RemoteFunction
	remote.OnServerInvoke = buy
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastBuy[player] = nil
	end)
end

return Shop
