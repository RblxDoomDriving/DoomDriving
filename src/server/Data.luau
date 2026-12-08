--!strict
-- Guardado de jugadores en DataStore: carga con bloqueo de sesión (evita que dos servidores pisen los datos),
-- reintentos con espera, autoguardado cada minuto y guardado al salir y al cerrar el servidor.
-- En Studio sin acceso a la API (Game Settings > Security) funciona en memoria y lo avisa.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Data = {}

export type Profile = {
	coins: number,
	best: number,
	upgrades: { [string]: number },
	receipts: { string }, -- últimos PurchaseId procesados (compras idempotentes)
}

local STORE_NAME = "DoomDriving_v1"
local LOCK_TIMEOUT = 90 -- s: si otro servidor no renueva el bloqueo en este tiempo, se considera muerto
local AUTOSAVE = 60

local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
local profiles: { [Player]: Profile } = {}
local persistent: { [Player]: boolean } = {}
local listeners: { (Player, Profile) -> () } = {}
local leaving: { (Player, Profile) -> () } = {}

local function default(): Profile
	return { coins = 0, best = 0, upgrades = {}, receipts = {} }
end

local function key(player: Player): string
	return `p_{player.UserId}`
end

local function load(player: Player): Profile?
	if not okStore then
		return nil
	end
	local attempts = if RunService:IsStudio() then 1 else 5
	for attempt = 1, attempts do
		local result: Profile? = nil
		local locked = false
		local ok, err = pcall(function()
			store:UpdateAsync(key(player), function(old)
				old = old or {}
				local lock = old.lock
				local busy = lock and lock.job ~= game.JobId and os.time() - lock.t < LOCK_TIMEOUT
				if busy and attempt < attempts then
					locked = true
					return nil -- no escribir: otro servidor la tiene
				end
				result = old.profile or default()
				return { profile = result, lock = { job = game.JobId, t = os.time() } }
			end)
		end)
		if ok and not locked then
			return result
		end
		if not ok then
			warn(`[DoomDriving] Carga de datos fallida ({attempt}/{attempts}):`, err)
		end
		if attempt < attempts then
			task.wait(2 * attempt)
		end
	end
	return nil
end

local function save(player: Player, release: boolean): boolean
	local profile = profiles[player]
	if not profile or not persistent[player] then
		return true -- nada que guardar (o modo memoria)
	end
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			store:UpdateAsync(key(player), function(old)
				old = old or {}
				if old.lock and old.lock.job ~= game.JobId then
					return nil -- otro servidor se quedó la sesión: no pisar sus datos
				end
				return { profile = profile, lock = if release then nil else { job = game.JobId, t = os.time() } }
			end)
		end)
		if ok then
			return true
		end
		warn(`[DoomDriving] Guardado fallido ({attempt}/3):`, err)
		task.wait(2 * attempt)
	end
	return false
end

local function onJoin(player: Player)
	local profile = load(player)
	persistent[player] = profile ~= nil
	if not profile then
		warn(`[DoomDriving] Datos de {player.Name} en memoria: no se guardarán`)
	end
	if player.Parent then
		profiles[player] = profile or default()
		Data.changed(player)
	end
end

function Data.get(player: Player): Profile?
	return profiles[player]
end

-- Espera a que el perfil esté cargado (máx. ~30 s).
function Data.waitFor(player: Player): Profile?
	for _ = 1, 300 do
		local profile = profiles[player]
		if profile or not player.Parent then
			return profile
		end
		task.wait(0.1)
	end
	return nil
end

function Data.save(player: Player): boolean
	return save(player, false)
end

function Data.onChanged(callback: (Player, Profile) -> ())
	table.insert(listeners, callback)
end

-- Se llama al salir un jugador, justo antes del último guardado (para volcar lo pendiente).
function Data.onLeaving(callback: (Player, Profile) -> ())
	table.insert(leaving, callback)
end

-- Avisar de un cambio (lo envía al cliente; el autoguardado lo persiste).
function Data.changed(player: Player)
	local profile = profiles[player]
	if profile then
		for _, callback in listeners do
			task.spawn(callback, player, profile)
		end
	end
end

function Data.start()
	Players.PlayerAdded:Connect(onJoin)
	for _, player in Players:GetPlayers() do
		task.spawn(onJoin, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			for _, callback in leaving do
				pcall(callback, player, profile)
			end
		end
		save(player, true)
		profiles[player] = nil
		persistent[player] = nil
	end)
	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				save(player, true)
				pending -= 1
			end)
		end
		while pending > 0 do
			task.wait(0.1)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player in profiles do
				task.spawn(save, player, false)
			end
		end
	end)
end

return Data
