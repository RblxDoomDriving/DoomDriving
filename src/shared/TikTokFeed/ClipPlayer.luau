--!nonstrict
-- ClipPlayer (cliente): reproduce un clip de Clips dentro de un contenedor de interfaz.
-- Crea un ViewportFrame + WorldModel con la escena de SceneBuilder, la anima en bucle con
-- SceneScripts y dispara los sonidos ("cues") sincronizados con el tiempo del clip.
-- Uso:
--   local player = ClipPlayer.new(contenedor, Clips[1])
--   player:step(os.clock(), sonidoActivo)  -- cada frame
--   player:destroy()                       -- al cambiar de clip
local SoundService = game:GetService("SoundService")

local BlockyFactory = require(script.Parent.BlockyFactory)
local CatFactory = require(script.Parent.CatFactory)
local Clips = require(script.Parent.Clips)
local Props = require(script.Parent.Props)
local SceneBuilder = require(script.Parent.SceneBuilder)
local SceneScripts = require(script.Parent.SceneScripts)

local ClipPlayer = {}
ClipPlayer.__index = ClipPlayer

ClipPlayer.MUSIC_VOLUME = 0.35

local audioFolder: Folder? = nil
local function getAudioFolder(): Folder
	if not audioFolder or not audioFolder.Parent then
		local folder = Instance.new("Folder")
		folder.Name = "PhoneFeedAudio"
		folder.Parent = SoundService
		audioFolder = folder
	end
	return audioFolder :: Folder
end

-- 1234 -> "1,2K", 1203000 -> "1,2M" (como en el feed original).
function ClipPlayer.format(n: number): string
	local s
	if n >= 1e6 then
		s = string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		s = string.format("%.1fK", n / 1e3)
	else
		return tostring(n)
	end
	s = s:gsub("%.0([KM])", "%1")
	return (s:gsub("%.", ","))
end

local function soundId(clip, name)
	if clip.soundIds and clip.soundIds[name] then
		return clip.soundIds[name]
	end
	return Clips.SOUNDS[name]
end

local function playSfx(clip, name, volume)
	local id = soundId(clip, name)
	if not id then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "SFX_" .. name
	s.SoundId = id
	s.Volume = volume or 0.6
	s.Parent = getAudioFolder()
	s:Play()
	task.delay(4, function()
		s:Destroy()
	end)
end

local function overlayFrame(parent, name, color)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 2
	f.Parent = parent
	return f
end

-- parent: GuiObject donde se dibuja el clip (ocupa todo su tamaño).
function ClipPlayer.new(parent: GuiObject, clip)
	local self = setmetatable({}, ClipPlayer)
	self.clip = clip
	self.t0 = os.clock()
	self.lastT = -1
	self.audible = false

	local root = Instance.new("Frame")
	root.Name = "Clip_" .. clip.id
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.ClipsDescendants = true
	self.root = root

	local vf = Instance.new("ViewportFrame")
	vf.Name = "Viewport"
	vf.Size = UDim2.fromScale(1, 1)
	vf.BorderSizePixel = 0
	vf.Parent = root
	local wm = Instance.new("WorldModel")
	wm.Parent = vf
	local cam = Instance.new("Camera")
	cam.FieldOfView = 45
	cam.Parent = vf
	vf.CurrentCamera = cam

	local model = SceneBuilder.build(clip.sceneName) or Instance.new("Model")
	vf.Ambient = model:GetAttribute("Ambient") or vf.Ambient
	vf.LightColor = model:GetAttribute("LightColor") or vf.LightColor
	vf.LightDirection = model:GetAttribute("LightDirection") or vf.LightDirection
	vf.BackgroundColor3 = model:GetAttribute("Background") or Color3.new(0, 0, 0)
	model.Parent = wm

	local flash = overlayFrame(root, "Flash", Color3.new(1, 1, 1))
	local fade = overlayFrame(root, "Fade", Color3.new(0, 0, 0))
	local overlay = Instance.new("TextLabel")
	overlay.Name = "OverlayText"
	overlay.BackgroundTransparency = 1
	overlay.AnchorPoint = Vector2.new(0.5, 0)
	overlay.Position = UDim2.fromScale(0.5, 0.1)
	overlay.Size = UDim2.fromScale(0.9, 0.07)
	overlay.Font = Enum.Font.GothamBlack
	overlay.TextColor3 = Color3.new(1, 1, 1)
	overlay.TextStrokeTransparency = 0.2
	overlay.TextScaled = true
	overlay.Visible = false
	overlay.ZIndex = 3
	overlay.Parent = root

	local ctx = {
		model = model,
		camera = cam,
		viewport = vf,
		Cat = CatFactory,
		Blocky = BlockyFactory,
		Props = Props,
		clip = clip,
	}
	function ctx.spawnCat(name)
		local ph = model:FindFirstChild(name, true)
		if not ph then
			local c = CatFactory.new({ color = "naranja", name = name })
			c.Model.Parent = model
			return c
		end
		return CatFactory.fromPlaceholder(ph)
	end
	function ctx.play(name, volume)
		if self.audible then
			playSfx(clip, name, volume)
		end
	end
	function ctx.text(str)
		if str then
			if overlay.Text ~= str then
				overlay.Text = str
			end
			overlay.Visible = true
		else
			overlay.Visible = false
		end
	end
	function ctx.flash(a)
		flash.BackgroundTransparency = 1 - math.clamp(a, 0, 1)
	end
	function ctx.fade(a)
		fade.BackgroundTransparency = 1 - math.clamp(a, 0, 1)
	end
	self.ctx = ctx

	self.def = SceneScripts[clip.sceneName]
	if self.def and self.def.init then
		local ok, res = pcall(self.def.init, ctx)
		if ok then
			self.state = res
		else
			warn(`[Phone] init {clip.sceneName}: {res}`)
			self.def = nil
		end
	end

	root.Parent = parent
	return self
end

-- Progreso del bucle actual (0..1), para la barra del vídeo.
function ClipPlayer:progress(): number
	return math.max(self.lastT, 0) / self.clip.duration
end

-- audible: si el móvil está a la vista, suenan música y efectos.
function ClipPlayer:setAudible(audible: boolean)
	if audible == self.audible then
		return
	end
	self.audible = audible
	if self.music then
		self.music:Destroy()
		self.music = nil
	end
	local id = soundId(self.clip, "music")
	if audible and id then
		local music = Instance.new("Sound")
		music.Name = "FeedMusic"
		music.SoundId = id
		music.Looped = true
		music.Volume = ClipPlayer.MUSIC_VOLUME
		music.Parent = getAudioFolder()
		music.TimePosition = math.max(self.lastT, 0)
		music:Play()
		self.music = music
	end
end

function ClipPlayer:step(now: number)
	if self.dead then
		return
	end
	local t = (now - self.t0) % self.clip.duration
	if self.audible and self.def and self.def.cues then
		local last = self.lastT
		for _, cue in self.def.cues do
			local hit
			if last < 0 then
				hit = cue.t <= t
			elseif t >= last then
				hit = cue.t > last and cue.t <= t
			else
				hit = cue.t > last or cue.t <= t -- dio la vuelta
			end
			if hit then
				playSfx(self.clip, cue.s, cue.v)
			end
		end
	end
	if self.music and self.lastT >= 0 and t < self.lastT then
		self.music.TimePosition = 0 -- la música vuelve a empezar con el bucle
	end
	self.lastT = t
	if self.def then
		local ok, err = pcall(self.def.update, self.ctx, self.state, t)
		if not ok then
			warn(`[Phone] update {self.clip.sceneName}: {err}`)
			self.def = nil
		end
	end
end

function ClipPlayer:destroy()
	self.dead = true
	if self.music then
		self.music:Destroy()
		self.music = nil
	end
	self.root:Destroy()
end

return ClipPlayer
