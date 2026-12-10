--!strict
-- Constantes propias del cliente, una sección por módulo de src/client.
-- Las que también usa el servidor, o forman parte de un contrato (docs/contratos.md), van en Shared.Config.
local Constants = {
	-- Phone: bajado, medio móvil abajo a la izquierda, inclinado como en la mano; subido, entero y recto.
	Phone = table.freeze({
		LOWERED = UDim2.fromScale(0.03, 1.3),
		RAISED = UDim2.fromScale(0.04, 0.96),
		LOWERED_TILT = -8, -- grados
		TWEEN_TIME = 0.25, -- segundos que tarda en subir o bajar
	}),
}

return table.freeze(Constants)
