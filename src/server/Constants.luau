--!strict
-- Constantes propias del servidor, una sección por módulo de src/server.
-- Las que también usa el cliente, o forman parte de un contrato (docs/contratos.md), van en Shared.Config.
local Constants = {
	-- Race: vigilancia de caídas, vuelcos y velocidades imposibles.
	Race = table.freeze({
		CHECK_INTERVAL = 0.5, -- segundos entre comprobaciones
		UPRIGHT_MIN_Y = 0.3, -- por debajo de este UpVector.Y el coche cuenta como volcado
		FINISH_RESPAWN_DELAY = 3, -- segundos entre cruzar la meta y volver a la salida
		SPAWN_DELAY = 0.5, -- segundos de espera para que el personaje termine de cargar
	}),

	-- Obstacles: peatones, animales y objetos que cruzan la carretera (se ajustan probando en Studio).
	Obstacles = table.freeze({
		CROSS_WARNING = 1.5, -- segundos avisando en el sitio antes de salir a la calzada
		CROSS_SPEED = table.freeze({ Pedestrian = 12, Dog = 20, Cow = 6, Ball = 24 }), -- studs/s
	}),

	-- Track: pista provisional de bloques.
	Track = table.freeze({
		OBSTACLE_SEED = 42, -- semilla fija: los obstáculos salen siempre en el mismo sitio
	}),

	-- Vehicles: coche provisional de bloques.
	Vehicles = table.freeze({
		WHEEL_WIDTH = 1, -- studs
		WHEEL_GAP = 0.25, -- holgura entre el chasis y cada rueda
		WHEEL_GRIP = PhysicalProperties.new(0.7, 2, 0, 100, 1),
		STEER_TORQUE = 50000, -- par máximo del servo de dirección
		STEER_SPEED = 8, -- rad/s del servo de dirección
	}),
}

return table.freeze(Constants)
