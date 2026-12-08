--!strict
-- Conducir con una mano (la otra sujeta el móvil), con ratón, como Half Grip: dentro del coche hay un volante y
-- una palanca de verdad (piezas locales, solo las ve este jugador). Se coge el volante por el aro y se gira
-- arrastrando alrededor del centro, como uno real (al soltarlo vuelve al centro); la palanca se coge por el
-- pomo y se arrastra arriba/abajo para R, N, 1, 2, 3.
-- Una sola mano: si coges la palanca, sueltas el volante. W/S aceleran y frenan; A/D son del móvil.
-- Lo que sale de aquí va a Inputs.driveThrottle/driveSteer, que lee shared/CarKeyboard (dentro del coche).
-- En táctil no hace nada: se usa el volante táctil de la plantilla.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local Drive = {}

local GEARS = { "R", "N", "1", "2", "3" } -- de delante (R) hacia atrás (3) en la palanca
local GEAR_ANGLE = 8 -- grados de palanca entre marchas (poco: que no se salga de la pantalla)
local MAX_TURN = math.rad(150) -- giro del aro para llegar a tope
local LEVER_PIXELS = 45 -- píxeles de arrastre por marcha
local RETURN_SPEED = 4 -- el volante vuelve al centro al soltarlo
local WHEEL_RADIUS = 0.75
-- Posición respecto a la cámara interior del coche (Chassis.InteriorCameraAttachment): delante y abajo
local WHEEL_OFFSET = CFrame.new(0, -0.75, -1.7) * CFrame.Angles(math.rad(-25), 0, 0)
local LEVER_OFFSET = CFrame.new(1.05, -1.25, -1.75)
local DARK = Color3.fromRGB(25, 25, 30)
local SKIN = Color3.fromRGB(230, 180, 140)

-- Acelerador que se manda a la plantilla según marcha, teclas y velocidad (fracción de la punta, + = adelante).
-- Solo R va hacia atrás; S frena. Fuera de 1ª no arranca; cada marcha tiene su tope.
local function throttleFor(gear: string, raw: number, speedFrac: number): number
	if gear == "R" then
		if raw > 0 then
			return -1 -- W en R: marcha atrás
		end
		return if raw < 0 and speedFrac < -0.01 then 1 else 0 -- S en R frena
	end
	if raw < 0 then
		return if speedFrac > 0.01 then -1 else 0 -- frena hasta parar, nunca va hacia atrás
	end
	if raw == 0 or gear == "N" then
		return 0
	end
	local band = Config.GEARS[tonumber(gear) :: number]
	if speedFrac < band.min then
		return 0 -- marcha demasiado larga: el motor no tira (se cala)
	end
	return band.max
end

do -- Self-check de las marchas
	assert(throttleFor("N", 1, 0) == 0, "N no debe acelerar")
	assert(throttleFor("1", 1, 0) == Config.GEARS[1].max, "1ª debe arrancar")
	assert(throttleFor("2", 1, 0) == 0, "2ª no debe arrancar")
	assert(throttleFor("2", -1, 0.5) == -1, "S debe frenar")
	assert(throttleFor("1", -1, 0) == 0, "S parado no va hacia atrás")
	assert(throttleFor("R", 1, 0) == -1, "R debe ir atrás")
end

local function piece(parent: Instance, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

function Drive.start()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return
	end
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera

	-- Piezas locales bajo la cámara: no se replican ni chocan; se colocan cada frame respecto al coche.
	local folder = Instance.new("Folder")
	folder.Name = "Cockpit"
	local wheelParts: { { part: BasePart, offset: CFrame } } = {}
	local rim: { [Instance]: boolean } = {} -- solo el aro se puede coger
	local function wheelPiece(size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?): BasePart
		local p = piece(folder, size, color, shape)
		table.insert(wheelParts, { part = p, offset = offset })
		return p
	end
	for i = 0, 23 do -- aro
		local a = i / 24 * math.pi * 2
		rim[
			wheelPiece(
				Vector3.new(0.12, 0.2, 0.14),
				CFrame.Angles(0, 0, a) * CFrame.new(0, WHEEL_RADIUS, 0),
				if i == 0 then Color3.fromRGB(220, 30, 60) else DARK -- marca roja arriba: se ve cuánto giras
			)
		] =
			true
	end
	wheelPiece(Vector3.new(WHEEL_RADIUS * 2, 0.1, 0.06), CFrame.identity, DARK) -- radio horizontal
	wheelPiece(Vector3.new(0.1, WHEEL_RADIUS, 0.06), CFrame.new(0, -WHEEL_RADIUS / 2, 0), DARK) -- radio inferior
	wheelPiece(
		Vector3.new(0.12, 0.36, 0.36),
		CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(220, 30, 60),
		Enum.PartType.Cylinder
	) -- centro

	local leverBase = piece(folder, Vector3.new(0.5, 0.12, 0.8), DARK)
	local stick = piece(folder, Vector3.new(0.08, 0.6, 0.08), Color3.fromRGB(150, 150, 160))
	local knob = piece(folder, Vector3.new(0.3, 0.3, 0.3), Color3.fromRGB(235, 235, 240), Enum.PartType.Ball)
	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(40, 40)
	label.StudsOffset = Vector3.new(0, 0.35, 0)
	label.AlwaysOnTop = true
	label.Parent = knob
	local gearText = Instance.new("TextLabel")
	gearText.Size = UDim2.fromScale(1, 1)
	gearText.BackgroundTransparency = 1
	gearText.Font = Enum.Font.FredokaOne
	gearText.TextScaled = true
	gearText.TextColor3 = Color3.new(1, 1, 1)
	gearText.TextStrokeTransparency = 0.3
	gearText.Parent = label
	local hand = piece(folder, Vector3.new(0.3, 0.22, 0.38), SKIN)

	local grabbable: { Instance } = { folder }
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = grabbable

	local steer = 0
	local gearIndex = 3 -- "1"
	local leverPos = 3.0 -- posición continua de la palanca mientras se arrastra (1 = R ... 5 = 3ª)
	local holding: "wheel" | "lever" | nil = nil
	local grabY, grabSteer, grabLever = 0, 0, 0
	local lastAngle, turned = 0, 0 -- ángulo del ratón alrededor del centro del volante y giro acumulado
	local wheelCenter = Vector3.zero
	local wheelHand = CFrame.identity -- dónde se cogió el aro (en coordenadas del volante)

	local function mouseAngle(): number
		local center = camera:WorldToViewportPoint(wheelCenter)
		local m = UserInputService:GetMouseLocation()
		return math.atan2(m.Y - center.Y, m.X - center.X)
	end
	local car: Model? = nil
	local hiddenWheel: BasePart? = nil

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.UserInputType ~= Enum.UserInputType.MouseButton1 or not car then
			return
		end
		local m = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(m.X, m.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 10, rayParams)
		if not hit then
			return
		end
		if hit.Instance == knob or hit.Instance == stick then
			holding = "lever"
			grabY = m.Y
			grabLever = leverPos
		elseif rim[hit.Instance] then
			holding = "wheel"
			grabSteer = steer
			lastAngle, turned = mouseAngle(), 0
			-- la mano se queda en el punto del aro donde se cogió y gira con él
			local rel = (wheelParts[1].part.CFrame * wheelParts[1].offset:Inverse()):PointToObjectSpace(hit.Position)
			local a = math.atan2(rel.Y, rel.X)
			wheelHand = CFrame.Angles(0, 0, a - math.pi / 2) * CFrame.new(0, WHEEL_RADIUS, 0.05)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		if holding == "wheel" then
			-- Girar arrastrando alrededor del centro: se suma el ángulo recorrido (sentido horario = derecha)
			local angle = mouseAngle()
			local delta = (angle - lastAngle + math.pi) % (2 * math.pi) - math.pi
			lastAngle = angle
			turned += delta
			steer = math.clamp(grabSteer + turned / MAX_TURN, -1, 1)
		elseif holding == "lever" then
			-- Arrastrar hacia abajo = palanca hacia atrás = marcha más alta
			leverPos = math.clamp(grabLever + (input.Position.Y - grabY) / LEVER_PIXELS, 1, #GEARS)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if holding == "lever" then
			gearIndex = math.clamp(math.round(leverPos), 1, #GEARS)
			leverPos = gearIndex
		end
		holding = nil
	end)

	-- Antes que la cámara y que el Controller de la plantilla
	RunService:BindToRenderStep("DoomDrive", Enum.RenderPriority.Input.Value + 1, function(dt)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local seat = if humanoid then humanoid.SeatPart else nil
		local seatCar = if seat then seat.Parent else nil
		local inputs = if seatCar then seatCar:FindFirstChild("Inputs") else nil
		local chassis = if seatCar and seatCar:IsA("Model") then seatCar.PrimaryPart else nil
		local anchor = if chassis then chassis:FindFirstChild("InteriorCameraAttachment") else nil
		if not inputs or not chassis or not seatCar or not anchor or not anchor:IsA("Attachment") then
			folder.Parent = nil
			return
		end
		folder.Parent = camera
		if seatCar ~= car then -- coche nuevo: 1ª, volante recto y su volante original oculto
			car = seatCar :: Model
			gearIndex, leverPos, steer, holding = 3, 3, 0, nil
			local original = seatCar:FindFirstChild("steering_and_rack", true)
			hiddenWheel = if original and original:IsA("BasePart") then original else nil
		end
		if hiddenWheel then
			hiddenWheel.LocalTransparencyModifier = 1
		end
		if holding ~= "wheel" then
			steer -= steer * math.min(dt * RETURN_SPEED, 1)
		end

		-- Colocar volante, palanca y mano
		local base = anchor.WorldCFrame
		local wheelCF = base * WHEEL_OFFSET * CFrame.Angles(0, 0, -steer * MAX_TURN)
		wheelCenter = wheelCF.Position
		for _, wp in wheelParts do
			wp.part.CFrame = wheelCF * wp.offset
		end
		local leverCF = base * LEVER_OFFSET
		leverBase.CFrame = leverCF
		local tilt = (leverPos - 3) * math.rad(GEAR_ANGLE) -- R delante, 3ª atrás
		local stickCF = leverCF * CFrame.Angles(-tilt, 0, 0) * CFrame.new(0, 0.3, 0)
		stick.CFrame = stickCF
		knob.CFrame = stickCF * CFrame.new(0, 0.35, 0)
		gearText.Text = GEARS[if holding == "lever" then math.round(leverPos) else gearIndex]
		hand.Transparency = if holding then 0 else 1
		if holding == "wheel" then
			hand.CFrame = wheelCF * wheelHand
		elseif holding == "lever" then
			hand.CFrame = knob.CFrame * CFrame.new(0, 0.12, 0)
		end

		local raw = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			raw += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			raw -= 1
		end
		local maxSpeed = ((car :: Model):GetAttribute("MaxSpeed") or 100) :: number
		local forward = -chassis.CFrame:VectorToObjectSpace(chassis.AssemblyLinearVelocity).Z
		local gear = GEARS[gearIndex]
		inputs:SetAttribute("driveSteer", steer)
		inputs:SetAttribute("driveThrottle", throttleFor(gear, raw, forward / maxSpeed))
	end)
end

return Drive
