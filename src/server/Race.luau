--!strict
-- Carrera: coche por jugador, checkpoints, meta y respawn. Decide el servidor.
-- El cliente no envía nada: RaceEvent solo va del servidor al cliente.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CheckpointRules = require(script.Parent.CheckpointRules)
local Vehicles = require(script.Parent.Vehicles)

type State = {
	car: Model?,
	expected: number, -- siguiente checkpoint
	lastTime: number,
	startTime: number,
	respawnAt: BasePart,
	flippedFor: number, -- segundos seguidos boca abajo
	lastPos: Vector3?, -- posición en el muestreo anterior (nil justo después de un respawn)
	lastPosTime: number,
}

local Race = {}

local states: { [Player]: State } = {}

-- Margen alrededor de un checkpoint dentro del que debe estar el coche para que cuente el toque.
local TOUCH_MARGIN = 20

-- Punto a ras de suelo bajo una pieza (spawn o checkpoint).
local function groundOf(part: BasePart): CFrame
	return part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
end

function Race.start(track: Folder)
	local raceEvent = Instance.new("RemoteEvent")
	raceEvent.Name = "RaceEvent"
	raceEvent.Parent = ReplicatedStorage

	local spawnPart = track:FindFirstChild("Spawn")
	assert(spawnPart and spawnPart:IsA("BasePart"), "Track sin pieza Spawn")

	local checkpoints: { BasePart } = {}
	for _, inst in track:GetDescendants() do
		if inst:IsA("BasePart") and inst:HasTag("Checkpoint") then
			assert(typeof(inst:GetAttribute("Index")) == "number", `{inst:GetFullName()} sin atributo Index`)
			table.insert(checkpoints, inst)
		end
	end
	assert(#checkpoints > 0, "Track sin checkpoints")
	table.sort(checkpoints, function(a, b)
		return (a:GetAttribute("Index") :: number) < (b:GetAttribute("Index") :: number)
	end)

	-- Tiempo mínimo para llegar a cada checkpoint desde el anterior a velocidad máxima.
	local minGaps: { number } = {}
	local prev = spawnPart.Position
	for i, cp in checkpoints do
		minGaps[i] = (cp.Position - prev).Magnitude / (Config.MAX_SPEED * Config.CHECKPOINT_TOLERANCE)
		prev = cp.Position
	end

	local function respawn(player: Player)
		local state = states[player]
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not state or not humanoid or humanoid.Health <= 0 then
			return
		end

		local old = state.car
		state.car = nil -- antes de destruirlo, para que su asiento vacío no dispare otro respawn
		if old then
			old:Destroy()
		end

		local car = Vehicles.spawn(player, groundOf(state.respawnAt))
		state.car = car
		local now = os.clock()
		state.lastTime = now
		state.flippedFor = 0
		state.lastPos = nil -- el salto al punto de respawn no cuenta como desplazamiento
		if state.expected == 1 then
			state.startTime = now
		end

		local seat = car:FindFirstChildWhichIsA("VehicleSeat") :: VehicleSeat
		seat:Sit(humanoid)
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if seat.Occupant == nil and state.car == car then
				task.defer(respawn, player)
			end
		end)
		raceEvent:FireClient(player, "Respawn", state.expected - 1)
	end

	for i, cp in checkpoints do
		cp.Touched:Connect(function(hit: BasePart)
			local car = hit:FindFirstAncestorWhichIsA("Model")
			local userId = if car then car:GetAttribute("OwnerUserId") else nil
			local player = if typeof(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
			local state = if player then states[player] else nil
			if not player or not state or state.car ~= car then
				return
			end

			-- El coche lo simula el cliente, y con él sus Touched: se comprueba que esté de verdad en el checkpoint.
			local root = car and car.PrimaryPart
			if not root then
				return
			end
			local offset = cp.CFrame:PointToObjectSpace(root.Position)
			local reach = cp.Size / 2 + Vector3.one * TOUCH_MARGIN
			if math.abs(offset.X) > reach.X or math.abs(offset.Y) > reach.Y or math.abs(offset.Z) > reach.Z then
				return
			end

			local now = os.clock()
			if not CheckpointRules.isValid(state.expected, state.lastTime, i, now, minGaps[i]) then
				return
			end

			state.expected = i + 1
			state.lastTime = now
			state.respawnAt = cp
			if i == #checkpoints then
				raceEvent:FireClient(player, "Finish", now - state.startTime)
				state.expected = 1
				state.respawnAt = spawnPart
				-- Solo si sigue en el mismo coche: si ya reapareció (vuelco, caída), no se le reinicia otra vez.
				task.delay(3, function()
					if states[player] == state and state.car == car then
						respawn(player)
					end
				end)
			else
				raceEvent:FireClient(player, "Checkpoint", i, #checkpoints)
			end
		end)
	end

	-- Caídas, vuelcos y velocidades imposibles: de vuelta al último checkpoint.
	task.spawn(function()
		local maxSpeed = Config.MAX_SPEED * Config.SPEED_TOLERANCE
		local interval = 0.5
		while true do
			task.wait(interval)
			for player, state in states do
				local root = if state.car then state.car.PrimaryPart else nil
				if root then
					-- La velocidad la replica el cliente y puede falsearla: se mide el desplazamiento real
					-- entre muestreos con el reloj del servidor. Solo en horizontal: ignora la caída libre.
					local now = os.clock()
					local pos = root.Position
					local flatSpeed = 0
					if state.lastPos then
						local d = pos - state.lastPos
						flatSpeed = Vector3.new(d.X, 0, d.Z).Magnitude / math.max(now - state.lastPosTime, interval)
					end
					state.lastPos = pos
					state.lastPosTime = now
					state.flippedFor = if root.CFrame.UpVector.Y < 0.3 then state.flippedFor + interval else 0
					if pos.Y < Config.FALL_Y or flatSpeed > maxSpeed or state.flippedFor >= Config.FLIP_TIME then
						respawn(player)
					end
				end
			end
		end
	end)

	local function onPlayer(player: Player)
		states[player] = {
			car = nil,
			expected = 1,
			lastTime = 0,
			startTime = 0,
			respawnAt = spawnPart,
			flippedFor = 0,
			lastPos = nil,
			lastPosTime = 0,
		}
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid")
			task.wait(0.5) -- deja que el personaje termine de cargar
			respawn(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
		task.spawn(respawn, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local state = states[player]
		states[player] = nil
		if state and state.car then
			state.car:Destroy()
		end
	end)
end

return Race
