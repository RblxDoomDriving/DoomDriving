-- Contratos mínimos de los siete esqueletos incluidos en el build de Rojo.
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

local paths = {
	"StarterPlayer.StarterPlayerScripts.Client.Driving",
	"StarterPlayer.StarterPlayerScripts.Client.HUD",
	"StarterPlayer.StarterPlayerScripts.Client.Mobile",
	"ServerScriptService.Server.Road",
	"ServerScriptService.Server.Obstacles",
	"ServerScriptService.Server.Match",
	"ServerScriptService.Server.Profile",
}

for _, path in paths do
	local instance = place
	for name in path:gmatch("[^%.]+") do
		instance = assert(instance:FindFirstChild(name), `Falta el módulo {path}`)
	end
	check(instance:IsA("ModuleScript"), `Clase incorrecta: {path}`)
	local loader = assert(loadstring(instance.Source, path))
	-- Los esqueletos no necesitan Roblox, require ni otras dependencias al cargarse.
	setfenv(loader, {})
	local module = loader()
	check(type(module) == "table", `{path} debe devolver una tabla`)

	local methods = { init = true, start = true, destroy = true }
	for key in module do
		check(methods[key] == true, `Método no previsto en el contrato de {path}: {key}`)
	end
	for method in methods do
		check(type(module[method]) == "function", `Falta {path}.{method}`)
	end

	-- Llamadas repetidas y un segundo ciclo: las funciones vacías no hacen trabajo.
	for _, method in { "init", "start", "start", "destroy", "destroy", "init", "start", "destroy" } do
		local ok, result = pcall(module[method])
		check(ok, `Error al ejecutar {path}.{method}: {result}`)
		check(result == nil, `{path}.{method} no debe devolver datos todavía`)
	end
end

print(`Contratos de módulos correctos: {#paths} módulos, {checked} comprobaciones`)
