-- Pruebas sobre el artefacto real de Rojo, sin arrancar Roblox Studio.
-- selene: allow(incorrect_standard_library_use)
local fs = require("@lune/fs")
-- selene: allow(incorrect_standard_library_use)
local roblox = require("@lune/roblox")

local place = roblox.deserializePlace(fs.readFile("DoomDriving.rbxlx"))
local checked = 0

local function check(condition: boolean, message: string)
	assert(condition, message)
	checked += 1
end

local function resolve(root, path: string)
	local current = root
	for name in path:gmatch("[^%.]+") do
		current = if name == "Parent" then current.Parent else current:FindFirstChild(name)
		assert(current, `No se puede resolver {path}`)
	end
	return current
end

local mounts = {
	{ directory = "src/server", path = "ServerScriptService.Server", class = "Script" },
	{ directory = "src/client", path = "StarterPlayer.StarterPlayerScripts.Client", class = "LocalScript" },
	{ directory = "src/shared", path = "ReplicatedStorage.Shared", class = "Folder" },
}

local scripts = {}
local function verifyDirectory(directory: string, instance)
	for _, entry in fs.readDir(directory) do
		local path = directory .. "/" .. entry
		if fs.isDir(path) then
			local child = instance:FindFirstChild(entry)
			assert(child, `Carpeta no incluida en Rojo: {path}`)
			verifyDirectory(path, child)
		elseif entry:match("%.luau$") or entry:match("%.lua$") then
			local stem = entry:gsub("%.luau?$", "")
			local class = "ModuleScript"
			if stem:match("%.server$") then
				class = "Script"
				stem = stem:gsub("%.server$", "")
			elseif stem:match("%.client$") then
				class = "LocalScript"
				stem = stem:gsub("%.client$", "")
			end
			local target = if stem == "init" then instance else instance:FindFirstChild(stem)
			assert(target, `Script no incluido en Rojo: {path}`)
			check(target.ClassName == class, `Clase incorrecta para {path}: {target.ClassName}`)
			check(
				target.Source:gsub("\r\n", "\n") == fs.readFile(path):gsub("\r\n", "\n"),
				`El contenido construido no coincide con {path}`
			)
			check(not scripts[target], `Dos archivos se corresponden con {target:GetFullName()}`)
			scripts[target] = path
		end
	end
end

for _, mount in mounts do
	local instance = resolve(place, mount.path)
	check(instance.ClassName == mount.class, `Montaje incorrecto: {mount.path}`)
	verifyDirectory(mount.directory, instance)
end

local assets = resolve(place, "ReplicatedStorage.Shared.Assets")
check(assets:IsA("Folder"), "Los assets compartidos deben estar en una carpeta")

local configModule = resolve(place, "ReplicatedStorage.Shared.Config")
local configLoader = assert(loadstring(configModule.Source, "Config"))
getfenv(configLoader).Enum = roblox.Enum
local config = configLoader()

-- Constantes de un solo lado: un Constants por carpeta, con una sección por módulo.
local function loadConstants(path: string)
	local loader = assert(loadstring(resolve(place, path).Source, path))
	local env = getfenv(loader)
	env.UDim2 = roblox.UDim2
	env.PhysicalProperties = roblox.PhysicalProperties
	return loader()
end
local constants = {
	["src/client/"] = loadConstants("StarterPlayer.StarterPlayerScripts.Client.Constants"),
	["src/server/"] = loadConstants("ServerScriptService.Server.Constants"),
}

-- Carriles, medidas y controles (docs/contratos.md): Config es la única fuente.
check(config.LANE_COUNT == 3 and config.LANE_WIDTH == 12, "El contrato fija 3 carriles de 12 studs")
check(#config.LANE_X == config.LANE_COUNT, "LANE_X debe tener un centro por carril")
for lane, x in config.LANE_X do
	-- El carril 1 es el de la izquierda del conductor; avanzando hacia +Z, la izquierda es +X.
	local expectedX = ((config.LANE_COUNT + 1) / 2 - lane) * config.LANE_WIDTH
	check(x == expectedX, `Centro del carril {lane} fuera de sitio: {x}`)
end
check(config.ROAD_WIDTH == config.LANE_COUNT * config.LANE_WIDTH, "ROAD_WIDTH debe ser la suma de los carriles")
check(config.LANE_X[config.LANE_START] == 0, "Se empieza en el carril central")
check(
	config.CAR_WIDTH + 2 * config.LANE_MARGIN <= config.LANE_WIDTH,
	"El coche no cabe en un carril con el margen acordado"
)
for _, key in { "LANE_LEFT_KEYS", "LANE_RIGHT_KEYS" } do
	check(#config[key] == 2, `{key}: una letra y una flecha`)
end
for _, key in { "REEL_PREV_KEY", "REEL_NEXT_KEY", "PHONE_KEY", "LIKE_KEY" } do
	check(config[key] ~= nil, `Falta el control {key}`)
end
check(config.SWIPE_MIN > 0, "SWIPE_MIN debe ser positivo")

-- El coche provisional se construye con las medidas del contrato, no con números sueltos.
local vehiclesSource = resolve(place, "ServerScriptService.Server.Vehicles").Source
check(vehiclesSource:find("Config.CAR_WIDTH", 1, true) ~= nil, "Vehicles debe usar Config.CAR_WIDTH")
local trackSource = resolve(place, "ServerScriptService.Server.Track").Source
check(trackSource:find("Config.ROAD_WIDTH", 1, true) ~= nil, "Track debe usar Config.ROAD_WIDTH")
check(trackSource:find("TrackLayout.obstacles", 1, true) ~= nil, "Track debe decidir los obstáculos con TrackLayout")
check(trackSource:find("Obstacles.spawn", 1, true) ~= nil, "Track debe colocar carros y camiones con Obstacles")
check(trackSource:find('"Obstacle"', 1, true) == nil, "Track no debe crear bloques de obstáculo propios")

-- Los obstáculos usan los carriles y las medidas del contrato.
local obstaclesSource = resolve(place, "ServerScriptService.Server.Obstacles").Source
for _, key in
	{
		"LANE_X",
		"LANE_WIDTH",
		"ROAD_Y",
		"RECYCLE_BEHIND",
	}
do
	check(obstaclesSource:find(`Config.{key}`, 1, true) ~= nil, `Obstacles debe usar Config.{key}`)
end
for kind in config.NEAR_MISS_KINDS do
	local name = kind:upper()
	local size = `{kind} = Vector3.new(Config.{name}_WIDTH, Config.{name}_HEIGHT, Config.{name}_LENGTH)`
	check(obstaclesSource:find(size, 1, true) ~= nil, `Obstacles debe crear {kind} con sus medidas de Config`)
end

-- Lo que cruza la carretera avisa antes, tiene velocidad y no da premio por pasar cerca.
local crossing = constants["src/server/"].Obstacles
check(crossing.CROSS_WARNING > 0, "Lo que cruza debe avisar antes de salir a la calzada")
for _, key in { "CROSS_WARNING", "CROSS_SPEED" } do
	check(obstaclesSource:find(`Constants.Obstacles.{key}`, 1, true) ~= nil, `Obstacles debe usar {key}`)
end
for _, kind in { "Pedestrian", "Dog", "Cow", "Ball" } do
	check((crossing.CROSS_SPEED[kind] or 0) > 0, `Falta la velocidad de cruce de {kind}`)
end
for kind in crossing.CROSS_SPEED do
	check(config.NEAR_MISS_KINDS[kind] == false, `{kind} cruza la carretera: no puede dar casi-choque`)
end

for side, sections in constants do
	for section in sections do
		check(fs.isFile(`{side}{section}.luau`), `Constants.{section} no corresponde a ningún módulo de {side}`)
	end
end

for instance, path in scripts do
	-- Contratos estáticos de las rutas require actualmente usadas por el juego.
	-- No es un parser general de Luau: cubre script.* y ReplicatedStorage.*.
	for expression in instance.Source:gmatch("require%(([%w_%.]+)%)") do
		local target
		if expression:match("^script%.") then
			target = resolve(instance, expression:sub(8))
		elseif expression:match("^ReplicatedStorage%.") then
			target = resolve(place, expression)
		else
			error(`Ruta require no cubierta por la validación en {path}: {expression}`)
		end
		check(target:IsA("ModuleScript"), `require no apunta a un ModuleScript: {path}: {expression}`)
	end
	for key in instance.Source:gmatch("Config%.([%w_]+)") do
		check(config[key] ~= nil, `Config.{key} no existe, usado por {path}`)
	end
	local own = constants[path:match("^src/%w+/") or ""]
	for section, key in instance.Source:gmatch("Constants%.(%w+)%.([%w_]+)") do
		check(own ~= nil, `{path} usa Constants pero su carpeta no tiene uno`)
		check(own[section] ~= nil and own[section][key] ~= nil, `Constants.{section}.{key} no existe, usado por {path}`)
	end
end

for _, instance in place:GetDescendants() do
	if instance:IsA("LuaSourceContainer") then
		check(scripts[instance] ~= nil, `Script inesperado en el artefacto: {instance:GetFullName()}`)
	end
end

-- Compatibilidad de los mensajes actuales del servidor con el HUD del cliente.
local raceSource = resolve(place, "ServerScriptService.Server.Race").Source
local clientSource = resolve(place, "StarterPlayer.StarterPlayerScripts.Client").Source
local sent = {}
local handled = {}
for kind in raceSource:gmatch('raceEvent:FireClient%(player, "([^"]+)"') do
	sent[kind] = true
end
for kind in clientSource:gmatch('kind == "([^"]+)"') do
	handled[kind] = true
end
for _, kind in { "Checkpoint", "Finish", "Respawn" } do
	check(sent[kind] == true, `El servidor ya no emite el mensaje requerido: {kind}`)
	check(handled[kind] == true, `El cliente ya no maneja el mensaje requerido: {kind}`)
end
for kind in sent do
	check(handled[kind] == true, `Mensaje del servidor sin manejador en el cliente: {kind}`)
end
for kind in handled do
	check(sent[kind] == true, `El cliente espera un mensaje que el servidor no emite: {kind}`)
end

-- Feed del móvil: cada clip necesita decorado (SceneBuilder) y animación (SceneScripts).
local feedPath = "ReplicatedStorage.Shared.TikTokFeed."
local clipsSource = resolve(place, feedPath .. "Clips").Source
local builderSource = resolve(place, feedPath .. "SceneBuilder").Source
local sceneScriptsSource = resolve(place, feedPath .. "SceneScripts").Source
local clipCount = 0
for sceneName in clipsSource:gmatch('sceneName = "([%w_]+)"') do
	clipCount += 1
	check(builderSource:find(`function builders.{sceneName}()`, 1, true) ~= nil, `Clip sin decorado: {sceneName}`)
	check(sceneScriptsSource:find(`S.{sceneName} = \{`, 1, true) ~= nil, `Clip sin animación: {sceneName}`)
end
check(clipCount > 0, "El feed del móvil no tiene clips")

-- Iconos de la interfaz: cada UIIcons.CLAVE usada por el juego existe en el módulo.
local icons =
	assert(loadstring(resolve(place, "StarterPlayer.StarterPlayerScripts.Client.UIIcons").Source, "UIIcons"))()
for instance, path in scripts do
	for key in instance.Source:gmatch("UIIcons%.(%u[%w_]*)") do
		check(type(icons[key]) == "string", `UIIcons.{key} no existe, usado por {path}`)
	end
end

-- El benchmark de clips (ClipBench) es una herramienta local: no se sube encendido.
check(config.PHONE_BENCH == false, "PHONE_BENCH solo se activa en local: no se sube en true")
-- Lo mismo con la prueba de los controles de carril (LaneInputDemo): encendida, A y D dejan de girar el coche.
check(config.LANE_INPUT_DEMO == false, "LANE_INPUT_DEMO solo se activa en local: no se sube en true")

-- Ejecuta el módulo de checkpoints incluido en el build (incluidos sus self-checks).
local rulesModule = resolve(place, "ServerScriptService.Server.CheckpointRules")
local rules = assert(loadstring(rulesModule.Source, "CheckpointRules"))()
local expected = 1
local lastTime = 0
local minGaps = { 2, 3, 2 }
local function touch(index: number, now: number): boolean
	if not rules.isValid(expected, lastTime, index, now, minGaps[expected]) then
		return false
	end
	expected += 1
	lastTime = now
	return true
end

check(not touch(2, 10), "No debe permitir saltar el primer checkpoint")
check(not touch(1, 1), "No debe permitir llegar demasiado rápido")
check(touch(1, 2), "Debe aceptar el primer checkpoint justo en el límite")
check(not touch(1, 4), "No debe permitir repetir un checkpoint")
check(not touch(2, 4.99), "No debe aceptar el segundo checkpoint antes del tiempo mínimo")
check(touch(2, 5), "Debe aceptar el segundo checkpoint")
check(touch(3, 7), "Debe aceptar la meta después de todos los checkpoints")
check(expected == 4, "La secuencia debe completar los tres checkpoints")

-- Respawn: conserva el siguiente checkpoint y reinicia el tiempo del tramo.
expected = 2
lastTime = 20
check(not touch(2, 22), "Respawn no debe permitir saltarse el tiempo mínimo")
check(touch(2, 23), "Debe permitir continuar la carrera tras respawn")

print(`Integración correcta: {checked} comprobaciones`)
