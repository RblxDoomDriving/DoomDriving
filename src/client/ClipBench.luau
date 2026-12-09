--!nonstrict
-- Benchmark de solo desarrollo de los clips del móvil (DOO-11). Se activa con Config.PHONE_BENCH;
-- imprime en la consola (Output / F9) líneas "[ClipBench]":
--   1) por clip: construir, cambiar y animar (tiempo de script) y piezas;
--   2) conduciendo: frame, CPU y GPU de dibujado y memoria sin móvil, con el móvil bajado y subido;
--   3) las alternativas (escena en ViewportFrame, vídeo en VideoFrame, spritesheet) en el mismo hueco.
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local ClipPlayer = require(ReplicatedStorage.Shared.TikTokFeed.ClipPlayer)
local Clips = require(ReplicatedStorage.Shared.TikTokFeed.Clips)

local REPS = 10
local FRAMES = 240
local SECONDS = 5 -- duración de cada escenario conduciendo
local SPEED = 40 -- studs/s a los que se empuja el coche durante la medición
local VIDEO = "rbxassetid://5608384572" -- vídeo de ejemplo de la documentación de Roblox
local SHEET = 1024 -- lado de cada hoja del spritesheet de prueba
local SHEETS = 4 -- hojas por clip: ~100 frames de 128x228 a 12 fps durante 8-9 s

local function stats(list)
	table.sort(list)
	return list[math.ceil(#list * 0.5)], list[math.ceil(#list * 0.95)], list[#list]
end

local function count(root)
	local n, parts = 0, 0
	for _, d in root:GetDescendants() do
		n += 1
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return n, parts
end

local function car(): Model?
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat and seat.Parent
end

return function(playerGui: PlayerGui, setRaised: (boolean) -> ())
	task.wait(3) -- que termine de cargar el resto del cliente
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClipBench"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui
	local host = Instance.new("Frame")
	host.Size = UDim2.fromOffset(270, 480) -- como la pantalla del móvil
	host.BackgroundTransparency = 1
	host.Parent = gui

	print("[ClipBench] clip      | new ms med/max | switch ms med/max | step ms med/p95 | inst parts")
	local prev = ClipPlayer.new(host, Clips[#Clips])
	for _, clip in ipairs(Clips) do -- Clips también lleva la clave SOUNDS
		local news, switches = {}, {}
		for _ = 1, REPS do
			local t = os.clock()
			local p = ClipPlayer.new(host, clip)
			news[#news + 1] = (os.clock() - t) * 1000
			p:destroy()
		end
		for _ = 1, REPS do
			local t = os.clock()
			prev:destroy()
			prev = ClipPlayer.new(host, clip)
			switches[#switches + 1] = (os.clock() - t) * 1000
		end
		local inst, parts = count(prev.root)
		local steps = {}
		for _ = 1, FRAMES do
			RunService.RenderStepped:Wait()
			local t = os.clock()
			prev:step(os.clock())
			steps[#steps + 1] = (os.clock() - t) * 1000
		end
		local nMed, _, nMax = stats(news)
		local sMed, _, sMax = stats(switches)
		local stMed, stP95 = stats(steps)
		print(
			string.format(
				"[ClipBench] %-9s | %6.2f %6.2f | %6.2f %6.2f | %6.3f %6.3f | %4d %4d",
				clip.sceneName,
				nMed,
				nMax,
				sMed,
				sMax,
				stMed,
				stP95,
				inst,
				parts
			)
		)
	end
	prev:destroy()

	-- Conduciendo: el coche se empuja recto y vuelve al punto de salida antes de cada escenario,
	-- para que todos dibujen el mismo tramo de carretera.
	local model = car()
	local start = model and model:GetPivot()
	local phoneGui = playerGui:FindFirstChild("Phone") :: ScreenGui?
	local function measure(label: string, eachFrame: (() -> ())?)
		if model and start then
			model:PivotTo(start)
		end
		task.wait(0.5)
		local frames, cpu, gpu = {}, {}, {}
		local t0 = os.clock()
		while os.clock() - t0 < SECONDS do
			frames[#frames + 1] = RunService.RenderStepped:Wait() * 1000
			cpu[#cpu + 1] = Stats.RenderCPUFrameTime * 1000
			gpu[#gpu + 1] = Stats.RenderGPUFrameTime * 1000
			local chassis = model and model.PrimaryPart
			if chassis then
				local v = chassis.CFrame.LookVector * SPEED
				chassis.AssemblyLinearVelocity = Vector3.new(v.X, chassis.AssemblyLinearVelocity.Y, v.Z)
			end
			if eachFrame then
				eachFrame()
			end
		end
		local fMed, fP95 = stats(frames)
		local cMed = stats(cpu)
		local gMed = stats(gpu)
		print(
			string.format(
				"[ClipBench] %-28s | frame ms %5.1f/%5.1f | render ms CPU %.2f GPU %.2f | mem MB total %.0f gui %.1f tex %.1f",
				label,
				fMed,
				fP95,
				cMed,
				gMed,
				Stats:GetTotalMemoryUsageMb(),
				Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Gui),
				Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture)
			)
		)
	end

	print(`[ClipBench] conduciendo a {SPEED} studs/s, {SECONDS} s por escenario (coche: {model ~= nil})`)
	if phoneGui then
		phoneGui.Enabled = false
	end
	measure("sin móvil")
	if phoneGui then
		phoneGui.Enabled = true
	end
	setRaised(false)
	measure("móvil bajado")
	setRaised(true)
	measure("móvil subido")
	setRaised(false)

	-- Alternativas en el mismo hueco (270x480), con el móvil real oculto.
	if phoneGui then
		phoneGui.Enabled = false
	end
	local heavy, heavyParts = Clips[1], 0
	for _, clip in ipairs(Clips) do
		local p = ClipPlayer.new(host, clip)
		local _, parts = count(p.root)
		p:destroy()
		if parts > heavyParts then
			heavy, heavyParts = clip, parts
		end
	end
	local t = os.clock()
	local scene = ClipPlayer.new(host, heavy)
	local loadMs = (os.clock() - t) * 1000
	measure(`A escena 3D ({heavy.sceneName}, {heavyParts} piezas)`, function()
		scene:step(os.clock())
	end)
	print(string.format("[ClipBench] A carga: %.1f ms, descarga 0", loadMs))
	scene:destroy()

	local video = Instance.new("VideoFrame")
	video.Size = UDim2.fromScale(1, 1)
	video.Looped = true
	video.Volume = 0
	video.Video = VIDEO
	video.Parent = host
	t = os.clock()
	while not video.IsLoaded and os.clock() - t < 20 do
		task.wait()
	end
	loadMs = (os.clock() - t) * 1000
	video:Play()
	measure(`B vídeo (cargado: {video.IsLoaded})`)
	print(
		string.format(
			"[ClipBench] B carga: %.0f ms hasta IsLoaded, %dx%d, %.1f s",
			loadMs,
			video.Resolution.X,
			video.Resolution.Y,
			video.TimeLength
		)
	)
	video:Destroy()

	-- Spritesheet de prueba: hojas generadas en memoria (no hay imágenes subidas), recorridas a 12 fps.
	local ok, err = pcall(function()
		local labels = {}
		t = os.clock()
		for i = 1, SHEETS do
			local image = AssetService:CreateEditableImage({ Size = Vector2.new(SHEET, SHEET) })
			local pixels = buffer.create(SHEET * SHEET * 4)
			buffer.fill(pixels, 0, 60 * i)
			image:WritePixelsBuffer(Vector2.zero, Vector2.new(SHEET, SHEET), pixels)
			local label = Instance.new("ImageLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.ImageRectSize = Vector2.new(128, 228)
			-- selene: allow(undefined_variable) -- Content existe en el motor; el std de selene 0.27 aún no lo trae
			label.ImageContent = Content.fromObject(image)
			label.Visible = i == 1
			label.Parent = host
			labels[i] = label
		end
		loadMs = (os.clock() - t) * 1000
		local t0 = os.clock()
		measure(`C spritesheet ({SHEETS} hojas {SHEET}px)`, function()
			local frame = math.floor((os.clock() - t0) * 12) % (SHEETS * 32)
			for i, label in labels do
				label.Visible = i == 1 + frame // 32
			end
			local cell = frame % 32
			labels[1 + frame // 32].ImageRectOffset = Vector2.new(cell % 8 * 128, cell // 8 * 228)
		end)
		print(
			string.format("[ClipBench] C carga: %.0f ms (en memoria; subidas reales habría que descargarlas)", loadMs)
		)
		for _, label in labels do
			label:Destroy()
		end
	end)
	if not ok then
		print(`[ClipBench] C spritesheet no se pudo medir: {err}`)
	end

	if phoneGui then
		phoneGui.Enabled = true
	end
	gui:Destroy()
	print("[ClipBench] fin")
end
