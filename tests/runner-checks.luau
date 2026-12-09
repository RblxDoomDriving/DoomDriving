-- Comprueba el código de salida real del runner, incluyendo caminos negativos.
-- selene: allow(incorrect_standard_library_use)
local process = require("@lune/process")

local success = process.exec("lune", { "run", "tests/unit" })
assert(success.ok, `La suite válida debe pasar:\n{success.stdout}\n{success.stderr}`)
for _, fixture in { "failure", "empty", "planning", "focus", "skip" } do
	local result = process.exec("lune", { "run", "tests/unit", "--fixture", fixture })
	assert(not result.ok, `El runner debe devolver error para el fixture {fixture}`)
	assert(result.stdout:find("Test results:", 1, true), `El fixture {fixture} debe llegar a ejecutar TestEZ`)
end
print("Runner verificado: suite válida y cinco modos de fallo")
