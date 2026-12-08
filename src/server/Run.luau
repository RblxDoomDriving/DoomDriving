--!strict
-- Partida: repartir pedidos contra reloj por la ciudad mientras ves vídeos en el móvil, con N vidas.
-- Cada entrega suma tiempo; los vídeos vistos y las entregas dan puntos. Golpes, tiempo, entregas, distancia,
-- likes, vídeos, casi-choques, combo y monedas se calculan aquí, en el servidor. El cliente solo envía
-- "like" y "vídeo visto", sin datos, y aquí se validan (vivo, conduciendo, ritmo máximo).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Stats = require(ReplicatedStorage.Shared.Stats)
local Tune = require(ReplicatedStorage.Shared.Tune)
local City = require(script.Parent.City)
local Data = require(script.Parent.Data)
local Traffic = require(script.Parent.Traffic)
local Vehicles = require(script.Parent.Vehicles)

type RunState = {
	alive: boolean,
	lives: number,
	distance: number, -- studs
	coins: number,
	likes: number,
	nearMisses: number,
	combo: number,
	comboUntil: number,
	invulnUntil: number,
	lastLike: number,
	lastReset: number,
	lastPos: Vector3?,
	flippedFor: number,
	awaitingRevive: boolean,
	revived: boolean,
	stats: Stats.Computed,
	nearCooldown: { [BasePart]: number },
	timeLeft: number,
	score: number,
	deliveries: number,
	videos: number,
	lastWatch: number,
	target: Vector3?,
	reason: string, -- por qué acabó: "crash" | "time"
}
type PlayerState = { car: Model?, run: RunState?, starting: boolean, ownsX2: boolean }

local Run = {}

local states: { [Player]: PlayerState } = {}
local layout: City.Layout
local runEvent: RemoteEvent
local TICK = 0.1

local function mult(run: RunState): number
	return 1 + math.min(run.combo, Config.COMBO_MAX) * 0.1
end

local function bump(run: RunState)
	run.combo += 1
	run.comboUntil = os.clock() + Config.COMBO_TIME
end

local function seat(player: Player, car: Model)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local seatPart = Vehicles.seatOf(car)
	if not character or not humanoid or humanoid.Health <= 0 or not seatPart then
		return
	end
	if humanoid.SeatPart == seatPart then
		return
	end
	-- Primero llevar al personaje al asiento y sentarlo un frame después: si sigue "saliendo" del coche
	-- anterior, Roblox ignora Sit.
	humanoid.Sit = false
	character:PivotTo(seatPart.CFrame * CFrame.new(0, 3, 0))
	task.defer(function()
		if seatPart.Parent and humanoid.Health > 0 then
			seatPart:Sit(humanoid)
		end
	end)
end

local function isFree(cf: CFrame, npcs: { BasePart }, ignore: Model?): boolean
	for _, root in npcs do
		if (root.Position - cf.Position).Magnitude < 35 then
			return false
		end
	end
	for _, root in CollectionService:GetTagged("PlayerCar") do
		if
			root:IsA("BasePart")
			and not (ignore and root:IsDescendantOf(ignore))
			and (root.Position - cf.Position).Magnitude < 60
		then
			return false
		end
	end
	return true
end

-- Salida libre más cercana a un punto (para recolocar el coche sin teletransportarlo lejos).
local function nearestSpawn(pos: Vector3, ignore: Model): CFrame
	local npcs = Traffic.carRoots()
	local best, bestDist = layout.spawns[1], math.huge
	for _, cf in layout.spawns do
		local d = (cf.Position - pos).Magnitude
		if d < bestDist and isFree(cf, npcs, ignore) then
			best, bestDist = cf, d
		end
	end
	return best
end

local function pickSpawn(): CFrame
	local npcs = Traffic.carRoots()
	for _ = 1, 20 do
		local cf = layout.spawns[math.random(1, #layout.spawns)]
		if isFree(cf, npcs, nil) then
			return cf
		end
	end
	return layout.spawns[math.random(1, #layout.spawns)]
end

local function summary(player: Player, run: RunState)
	local profile = Data.get(player)
	return {
		reason = run.reason,
		score = math.floor(run.score),
		deliveries = run.deliveries,
		videos = run.videos,
		distance = math.floor(run.distance * Config.STUD_TO_METER),
		coins = math.floor(run.coins),
		likes = run.likes,
		nearMisses = run.nearMisses,
		best = if profile then profile.best else 0,
		canRevive = run.awaitingRevive,
	}
end

local function destroyCar(state: PlayerState)
	local car = state.car
	state.car = nil
	if car then
		car:Destroy()
	end
end

local startRun: (Player) -> ()

-- Guardar lo ganado y empezar otra ruta.
local function finish(player: Player)
	local state = states[player]
	local run = if state then state.run else nil
	if not state or not run or run.alive then
		return
	end
	run.awaitingRevive = false
	local profile = Data.get(player)
	if profile then
		local earned = math.floor(run.coins * (if state.ownsX2 then 2 else 1))
		profile.coins += earned
		profile.best = math.max(profile.best, math.floor(run.score)) -- récord de puntos
		Data.changed(player)
		runEvent:FireClient(player, "Banked", earned)
	end
	state.run = nil
	task.delay(Config.NEXT_RUN_DELAY, function()
		if states[player] == state and not state.run then
			destroyCar(state)
			startRun(player)
		end
	end)
end

local function die(player: Player, run: RunState, reason: string)
	run.alive = false
	run.reason = reason
	run.combo = 0
	local state = states[player]
	if state and state.car then
		state.car:SetAttribute("Disabled", true)
	end
	run.awaitingRevive = Config.PRODUCTS.Revive ~= 0 and not run.revived
	runEvent:FireClient(player, "RunOver", summary(player, run))
	if run.awaitingRevive then
		task.delay(Config.REVIVE_WINDOW, function()
			if state and state.run == run and run.awaitingRevive then
				finish(player)
			end
		end)
	else
		task.delay(2.5, finish, player)
	end
end

local function damage(player: Player, run: RunState, kind: string, detail: string?)
	local now = os.clock()
	if not run.alive or now < run.invulnUntil then
		return
	end
	print(`[DoomDriving] {player.Name} -1 vida ({kind}{if detail then ": " .. detail else ""})`)
	run.lives -= 1
	run.invulnUntil = now + Tune.v.INVULNERABLE_TIME
	run.combo = 0
	runEvent:FireClient(player, "Hit", kind, run.lives)
	if run.lives <= 0 then
		die(player, run, "crash")
	end
end

local function onTouch(player: Player, mine: BasePart, hit: BasePart)
	local state = states[player]
	local run = if state then state.run else nil
	if not state or not run or not run.alive or not state.car or not mine:IsDescendantOf(state.car) then
		return
	end
	local root = state.car.PrimaryPart
	if not root then
		return
	end
	local model = hit:FindFirstAncestorWhichIsA("Model")
	local relSpeed = (root.AssemblyLinearVelocity - hit.AssemblyLinearVelocity).Magnitude
	if model and model:HasTag("Pedestrian") then
		if root.AssemblyLinearVelocity.Magnitude > Tune.v.PED_HIT_SPEED then
			damage(player, run, "ped", hit:GetFullName())
		end
	elseif model and model:HasTag("NpcCar") then
		if relSpeed > Tune.v.HIT_SPEED then
			damage(player, run, "car", hit:GetFullName())
		end
	elseif hit:HasTag("Solid") then
		if relSpeed > Tune.v.WALL_HIT_SPEED then
			damage(player, run, "wall", hit:GetFullName())
		end
	end
end

-- Nuevo pedido en una salida de la ciudad, ni muy cerca ni muy lejos del jugador.
local function newDelivery(player: Player, run: RunState, from: Vector3)
	local candidates = {}
	for _, cf in layout.spawns do
		local d = (cf.Position - from).Magnitude
		if d >= Config.DELIVERY_DIST[1] and d <= Config.DELIVERY_DIST[2] then
			table.insert(candidates, cf.Position)
		end
	end
	local target = if #candidates > 0
		then candidates[math.random(1, #candidates)]
		else layout.spawns[math.random(1, #layout.spawns)].Position
	run.target = target
	runEvent:FireClient(player, "Delivery", target, City.address(target))
end

local function spawnCar(player: Player, state: PlayerState, stats: Stats.Computed)
	destroyCar(state)
	local car = Vehicles.spawn(player, pickSpawn(), stats)
	state.car = car
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			part.Touched:Connect(function(hit)
				onTouch(player, part, hit)
			end)
		end
	end
	seat(player, car)
end

startRun = function(player: Player)
	local state = states[player]
	if not state or state.starting or state.run then
		return
	end
	state.starting = true
	local profile = Data.waitFor(player)
	state.starting = false
	if not profile or states[player] ~= state then
		return
	end
	local stats = Stats.compute(profile.upgrades)
	state.run = {
		alive = true,
		lives = stats.lives,
		distance = 0,
		coins = 0,
		likes = 0,
		nearMisses = 0,
		combo = 0,
		comboUntil = 0,
		invulnUntil = os.clock() + 2,
		lastLike = 0,
		lastReset = 0,
		lastPos = nil,
		flippedFor = 0,
		awaitingRevive = false,
		revived = false,
		stats = stats,
		nearCooldown = {},
		timeLeft = Config.START_TIME,
		score = 0,
		deliveries = 0,
		videos = 0,
		lastWatch = 0,
		target = nil,
		reason = "crash",
	}
	spawnCar(player, state, stats)
	runEvent:FireClient(player, "RunStart", stats.lives)
	local root = if state.car then state.car.PrimaryPart else nil
	newDelivery(player, state.run :: RunState, if root then root.Position else Vector3.zero)
end

-- Revivir pagado (lo llama Monetization). true si había una partida esperando.
function Run.revive(player: Player): boolean
	local state = states[player]
	local run = if state then state.run else nil
	if not state or not run or not run.awaitingRevive then
		return false
	end
	run.awaitingRevive = false
	run.revived = true
	run.alive = true
	run.lives = 1
	run.timeLeft = math.max(run.timeLeft, 20)
	run.invulnUntil = os.clock() + 3
	if state.car then
		state.car:SetAttribute("Disabled", false)
		seat(player, state.car)
	end
	runEvent:FireClient(player, "Revived", run.lives)
	return true
end

function Run.setX2(player: Player, owns: boolean)
	local state = states[player]
	if state then
		state.ownsX2 = owns
	end
end

-- Mejoras compradas a mitad de partida: velocidad y giro se aplican al momento.
function Run.refreshStats(player: Player)
	local state = states[player]
	local profile = Data.get(player)
	if state and state.run and state.car and profile then
		local stats = Stats.compute(profile.upgrades)
		state.run.stats.maxSpeed = stats.maxSpeed
		state.run.stats.steerAssist = stats.steerAssist
		state.run.stats.likeCoins = stats.likeCoins
		state.run.stats.nearMissRadius = stats.nearMissRadius
		Vehicles.applyStats(state.car, state.run.stats)
	end
end

-- DEV: el panel F2 cambió un ajuste del coche; aplicarlo a todos los coches ya en juego.
function Run.reapplyCars()
	for _, state in states do
		if state.car then
			Vehicles.applyStats(state.car)
		end
	end
end

-- Recolocar el coche (atascado, encajado…): a la salida libre más cercana, sin perder vida.
local function onReset(player: Player)
	local state = states[player]
	local run = if state then state.run else nil
	local car = if state then state.car else nil
	local root = if car then car.PrimaryPart else nil
	local now = os.clock()
	if not run or not run.alive or not car or not root or now - run.lastReset < Config.RESET_COOLDOWN then
		return
	end
	run.lastReset = now
	Vehicles.place(car, nearestSpawn(root.Position, car))
	run.lastPos = nil -- el salto no cuenta como distancia
	run.invulnUntil = now + 1
end

local function onLike(player: Player)
	local state = states[player]
	local run = if state then state.run else nil
	local root = if state and state.car then state.car.PrimaryPart else nil
	local now = os.clock()
	if not run or not run.alive or not root or now - run.lastLike < Config.LIKE_COOLDOWN then
		return
	end
	-- Solo cuenta si vas conduciendo: dar likes parado no tiene riesgo
	if root.AssemblyLinearVelocity.Magnitude < Config.LIKE_MIN_SPEED then
		return
	end
	run.lastLike = now
	run.likes += 1
	bump(run)
	local amount = run.stats.likeCoins * mult(run)
	run.coins += amount
	runEvent:FireClient(player, "Like", math.floor(amount))
end

-- Vídeo visto entero en el móvil: puntos (más a más velocidad) y una moneda. Sin datos del cliente.
local function onWatch(player: Player)
	local state = states[player]
	local run = if state then state.run else nil
	local root = if state and state.car then state.car.PrimaryPart else nil
	local now = os.clock()
	if not run or not run.alive or not root or now - run.lastWatch < Config.WATCH_TIME * 0.8 then
		return
	end
	local speed = root.AssemblyLinearVelocity.Magnitude
	if speed < Config.LIKE_MIN_SPEED then
		return -- ver vídeos parado no tiene riesgo
	end
	run.lastWatch = now
	run.videos += 1
	bump(run)
	local speedBonus = 1 + math.clamp(speed / Vehicles.topSpeed(run.stats), 0, 1)
	local points = Config.WATCH_POINTS * speedBonus * mult(run)
	run.score += points
	run.coins += mult(run)
	runEvent:FireClient(player, "Watched", math.floor(points))
end

local function tick(player: Player, state: PlayerState, npcs: { BasePart })
	local run = state.run
	local car = state.car
	local root = if car then car.PrimaryPart else nil
	if not run or not car or not root then
		return
	end
	local now = os.clock()
	local pos = root.Position
	local vel = root.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude

	if run.alive then
		-- Distancia: acotada a lo físicamente posible (un teletransporte o speedhack no da monedas)
		if run.lastPos then
			local delta = Vector3.new(pos.X - run.lastPos.X, 0, pos.Z - run.lastPos.Z).Magnitude
			local moved = math.min(delta, Vehicles.topSpeed(run.stats) * Config.SPEED_TOLERANCE * TICK)
			run.distance += moved
			run.coins += moved * Config.STUD_TO_METER * Tune.v.COINS_PER_METER * mult(run)
		end
		if now > run.comboUntil then
			run.combo = 0
		end
		-- Reloj y entregas
		run.timeLeft -= TICK
		if run.timeLeft <= 0 then
			run.timeLeft = 0
			die(player, run, "time")
			return
		end
		local target = run.target
		if target and Vector3.new(pos.X - target.X, 0, pos.Z - target.Z).Magnitude < Config.DELIVERY_RADIUS then
			run.deliveries += 1
			bump(run)
			run.timeLeft += Config.DELIVERY_TIME
			local coins = Config.DELIVERY_COINS * mult(run)
			run.coins += coins
			run.score += Config.DELIVERY_POINTS * mult(run)
			runEvent:FireClient(player, "Delivered", math.floor(coins), Config.DELIVERY_TIME)
			newDelivery(player, run, pos)
		end
		-- Casi-choques: pasar muy cerca de un coche a buena velocidad sin tocarlo
		if flatSpeed > Config.NEAR_MISS_SPEED and now > run.invulnUntil then
			local radius = run.stats.nearMissRadius * Tune.v.NEAR_MISS_RADIUS_MULT
			for _, npc in npcs do
				if (npc.Position - pos).Magnitude < radius and (run.nearCooldown[npc] or 0) < now then
					run.nearCooldown[npc] = now + 3
					run.nearMisses += 1
					bump(run)
					local amount = Config.NEAR_MISS_COINS * mult(run)
					run.coins += amount
					runEvent:FireClient(player, "NearMiss", math.floor(amount))
				end
			end
		end
		-- Que el jugador no se quede fuera del coche (saltó, murió, se reseteó…)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid and humanoid.SeatPart ~= Vehicles.seatOf(car) then
			seat(player, car)
		end
	end
	run.lastPos = pos

	-- Volcado: enderezar el coche donde está
	run.flippedFor = if root.CFrame.UpVector.Y < 0.3 then run.flippedFor + TICK else 0
	if run.flippedFor >= Config.FLIP_TIME then
		run.flippedFor = 0
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if look.Magnitude < 0.1 then
			look = Vector3.zAxis
		end
		local ground = Vector3.new(pos.X, layout.groundY, pos.Z)
		Vehicles.place(car, CFrame.lookAt(ground, ground + look.Unit))
	end
	-- Caída fuera del mapa: vida menos y coche nuevo
	if pos.Y < Config.FALL_Y and run.alive then
		damage(player, run, "fall")
		if run.alive then
			spawnCar(player, state, run.stats)
			run.lastPos = nil
		end
	end
end

function Run.start(cityLayout: City.Layout)
	layout = cityLayout
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	runEvent = remotes:WaitForChild("RunEvent") :: RemoteEvent
	local likeEvent = remotes:WaitForChild("Like") :: RemoteEvent
	likeEvent.OnServerEvent:Connect(onLike) -- sin argumentos: no hay nada del cliente que validar salvo el ritmo
	local resetEvent = remotes:WaitForChild("Reset") :: RemoteEvent
	resetEvent.OnServerEvent:Connect(onReset)
	local watchEvent = remotes:WaitForChild("Watch") :: RemoteEvent
	watchEvent.OnServerEvent:Connect(onWatch) -- sin argumentos: se valida el ritmo y que vayas conduciendo

	Data.onChanged(function(player, profile)
		runEvent:FireClient(player, "Profile", profile.coins, profile.upgrades, profile.best)
	end)

	local function onPlayer(player: Player)
		local state: PlayerState = { car = nil, run = nil, starting = false, ownsX2 = false }
		states[player] = state
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid")
			task.wait(0.5) -- deja que el personaje termine de cargar
			if state.car and state.run then
				seat(player, state.car)
			else
				startRun(player)
			end
		end)
		if player.Character then
			task.spawn(startRun, player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	-- Lo ganado en la ruta actual no se pierde al salir (Data lo llama antes del último guardado)
	Data.onLeaving(function(player, profile)
		local state = states[player]
		local run = if state then state.run else nil
		if state and run then
			profile.coins += math.floor(run.coins * (if state.ownsX2 then 2 else 1))
			state.run = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		if state then
			destroyCar(state)
		end
		-- El estado se borra un poco después: Data.onLeaving aún lo necesita para volcar las monedas
		task.delay(5, function()
			states[player] = nil
		end)
	end)

	local sinceBroadcast = 0
	task.spawn(function()
		while true do
			task.wait(TICK)
			local npcs = Traffic.carRoots()
			sinceBroadcast += TICK
			local broadcast = sinceBroadcast >= 0.2
			if broadcast then
				sinceBroadcast = 0
			end
			for player, state in states do
				if not player.Parent then
					continue
				end
				tick(player, state, npcs)
				local run = state.run
				if broadcast and run then
					runEvent:FireClient(player, "State", {
						lives = run.lives,
						distance = math.floor(run.distance * Config.STUD_TO_METER),
						time = math.ceil(run.timeLeft),
						score = math.floor(run.score),
						coins = math.floor(run.coins),
						combo = run.combo,
						mult = mult(run),
						invulnerable = os.clock() < run.invulnUntil,
					})
				end
			end
		end
	end)
end

return Run
