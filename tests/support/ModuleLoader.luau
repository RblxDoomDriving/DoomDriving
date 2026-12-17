-- Adaptador limitado para cargar ModuleScripts deserializados en Lune.
-- No simula física, red ni servicios del motor; no es un sandbox de seguridad.
-- selene: allow(incorrect_standard_library_use)
local roblox = require("@lune/roblox")

-- Tipos de datos e instancias sueltas que Lune sabe crear; siguen sin existir game ni workspace.
local DATA_GLOBALS = { "Instance", "Vector3", "CFrame", "Color3" }

local ModuleLoader = {}

function ModuleLoader.new(framework)
	local loaded = {}
	local loading = {}
	local frameworkGlobals = {}
	local testService = {
		Error = function(_, message)
			warn(message)
		end,
	}
	local reportingGame = {
		GetService = function(_, name)
			assert(name == "TestService", `Servicio no disponible en pruebas puras: {name}`)
			return testService
		end,
	}

	local function loadModule(module)
		assert(module:IsA("ModuleScript"), "El adaptador solo acepta ModuleScripts")
		if loaded[module] ~= nil then
			return loaded[module]
		end
		assert(not loading[module], `Dependencia circular: {module:GetFullName()}`)
		loading[module] = true

		local chunk = assert(loadstring(module.Source, module:GetFullName()))
		local environment = setmetatable({}, { __index = getfenv(chunk) })
		environment.script = module
		environment.require = loadModule
		environment.Enum = roblox.Enum
		-- Solo TestEZ recibe su reloj y el adaptador de mensajes TestService.
		if module == framework or module:IsDescendantOf(framework) then
			environment.game = reportingGame
			environment.tick = os.clock
			environment._G = frameworkGlobals
		else
			for _, name in DATA_GLOBALS do
				environment[name] = roblox[name]
			end
		end
		setfenv(chunk, environment)
		local result = chunk()
		assert(result ~= nil, `El módulo debe devolver un valor: {module:GetFullName()}`)
		loaded[module] = result
		loading[module] = nil
		return result
	end

	return loadModule
end

return ModuleLoader
