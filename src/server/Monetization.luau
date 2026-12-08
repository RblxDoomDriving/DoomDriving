--!strict
-- Compras con Robux. Los productos se configuran en Config (IDs del Creator Dashboard; 0 = desactivado).
-- ProcessReceipt es idempotente: cada PurchaseId se aplica una sola vez y se guarda antes de confirmar.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Run = require(script.Parent.Run)

local Monetization = {}

local MAX_RECEIPTS = 50
local REVIVE_FALLBACK_COINS = 300 -- si compra revivir cuando ya no hay partida que revivir

local handlers: { [number]: (Player, Data.Profile) -> () } = {}

local function setupHandlers()
	local revive = Config.PRODUCTS.Revive
	if revive ~= 0 then
		handlers[revive] = function(player, profile)
			if not Run.revive(player) then
				profile.coins += REVIVE_FALLBACK_COINS
			end
		end
	end
	for name, coins in Config.PRODUCT_COINS do
		local id = (Config.PRODUCTS :: any)[name] :: number
		if id and id ~= 0 then
			handlers[id] = function(_, profile)
				profile.coins += coins
			end
		end
	end
end

local function processReceipt(receipt): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = if player then Data.get(player) else nil
	if not player or not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox lo reintenta cuando vuelva
	end
	if table.find(profile.receipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- ya aplicado
	end
	local handler = handlers[receipt.ProductId]
	if not handler then
		warn("[DoomDriving] Producto sin handler:", receipt.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(handler, player, profile)
	if not ok then
		warn("[DoomDriving] Error aplicando compra:", err)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(profile.receipts, receipt.PurchaseId)
	while #profile.receipts > MAX_RECEIPTS do
		table.remove(profile.receipts, 1)
	end
	Data.changed(player)
	-- Confirmar solo si quedó guardado; si no, Roblox reintenta y el recibo evita duplicarlo en esta sesión.
	if not Data.save(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function checkPass(player: Player)
	if Config.GAMEPASS_X2 == 0 then
		return
	end
	local ok, owns =
		pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, Config.GAMEPASS_X2)
	Run.setX2(player, ok and owns == true)
end

function Monetization.start()
	setupHandlers()
	MarketplaceService.ProcessReceipt = processReceipt
	Players.PlayerAdded:Connect(function(player)
		task.wait(1) -- después de que Run cree su estado
		checkPass(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPass, player)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and passId == Config.GAMEPASS_X2 then
			Run.setX2(player, true)
		end
	end)
end

return Monetization
