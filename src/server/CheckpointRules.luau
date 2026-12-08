--!strict
-- Regla pura de checkpoints (sin Instances), para poder comprobarla con asserts.
local CheckpointRules = {}

-- ¿Es válido tocar el checkpoint `index` en el instante `now`?
-- `minGap` = tiempo mínimo para recorrer la distancia desde el anterior a velocidad máxima.
function CheckpointRules.isValid(
	expected: number,
	lastTime: number,
	index: number,
	now: number,
	minGap: number
): boolean
	return index == expected and now - lastTime >= minGap
end

-- Self-check al cargar: si alguien rompe la regla, el servidor falla al arrancar.
do
	local isValid = CheckpointRules.isValid
	assert(isValid(2, 10, 2, 12, 1.5), "checkpoint válido rechazado")
	assert(not isValid(2, 10, 3, 12, 1.5), "salto de checkpoint aceptado")
	assert(not isValid(2, 10, 1, 12, 1.5), "checkpoint anterior aceptado")
	assert(not isValid(2, 10, 2, 10.5, 1.5), "checkpoint imposible de rápido aceptado")
end

return CheckpointRules
