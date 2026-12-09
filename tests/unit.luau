-- Runner TestEZ para lógica pura; ejecutar desde la raíz: lune run tests/unit
-- selene: allow(incorrect_standard_library_use)
local fs = require("@lune/fs")
-- selene: allow(incorrect_standard_library_use)
local process = require("@lune/process")
-- selene: allow(incorrect_standard_library_use)
local roblox = require("@lune/roblox")
-- selene: allow(incorrect_standard_library_use)
local ModuleLoader = require("./support/ModuleLoader")
-- selene: allow(incorrect_standard_library_use)
local ResultGuard = require("./support/ResultGuard")

local fixtures = {
	failure = 'return function() it("fallo intencional", function() expect(true).to.equal(false) end) end',
	empty = "return function() end",
	planning = 'return function() it("prueba válida", function() expect(true).to.equal(true) end) error("error intencional de planificación") end',
	focus = 'return function() fit("focus prohibido", function() expect(true).to.equal(true) end) end',
	skip = 'return function() xit("skip prohibido", function() end) end',
}
local fixture
if #process.args > 0 then
	assert(#process.args == 2 and process.args[1] == "--fixture", "Uso: lune run tests/unit [--fixture nombre]")
	fixture = assert(fixtures[process.args[2]], "Fixture desconocido")
end

fs.writeDir("tests/.generated")
local build = process.exec("rojo", { "build", "tests/unit.project.json", "--output", "tests/.generated/unit.rbxlx" })
assert(build.ok, `No se pudo construir el lugar de pruebas:\n{build.stderr}`)
local place = roblox.deserializePlace(fs.readFile("tests/.generated/unit.rbxlx"))
local storage = place:FindFirstChild("ServerStorage")
assert(storage, "Falta ServerStorage en el lugar de pruebas")
local framework = storage:FindFirstChild("TestEZ")
local specs = storage:FindFirstChild("Specs")
assert(framework and specs, "Faltan TestEZ o Specs en el lugar de pruebas")

if fixture then
	specs:ClearAllChildren()
	local module = roblox.Instance.new("ModuleScript")
	module.Name = "RunnerFixture.spec"
	module.Source = fixture
	module.Parent = specs
end

local loadModule = ModuleLoader.new(framework)
local TestEZ = loadModule(framework)
local results = TestEZ.TestBootstrap:run({ specs })
ResultGuard.check(results)
print(`TestEZ correcto: {results.successCount} pruebas`)
