--!strict
-- Constantes compartidas entre servidor y cliente, y valores de los contratos (docs/contratos.md).
-- Las de un solo lado van en el Constants de src/client o de src/server, una sección por módulo.
local Config = {
	VERSION = "0.2.0",

	-- Conducción (se ajustan probando en Studio)
	MAX_SPEED = 120, -- studs/s
	INITIAL_SPEED = 60, -- contrato futuro: avance automático; no modifica Drive
	SPEED_RAMP_DISTANCE = 5000, -- studs totales para subir linealmente de INITIAL_SPEED a MAX_SPEED
	WHEEL_RADIUS = 2,
	MOTOR_TORQUE = 60000,
	MOTOR_ACCEL = 40, -- rad/s²: las ruedas ganan velocidad poco a poco (sin esto patinan y el coche trompea)
	COAST_TORQUE = 500, -- par al soltar el acelerador: el coche rueda en vez de frenar en seco
	MAX_STEER = 45, -- grados (solo visual: las ruedas delanteras)
	TURN_RATE = 2.5, -- rad/s de giro del coche con A/D a fondo
	TURN_FULL_SPEED = 20, -- studs/s a partir de los que el giro es completo (parado no gira)
	DRIVE_SIGN = -1, -- shortcut: si el coche va marcha atrás con W, cambiar a 1
	STEER_SIGN = -1, -- shortcut: si gira al revés, cambiar a 1

	-- Carriles y medidas (contrato: docs/contratos.md). La carretera está centrada en X = 0 y se avanza hacia +Z.
	LANE_COUNT = 3,
	LANE_WIDTH = 12, -- studs
	-- Centro de cada carril en X. El 1 es el de la izquierda del conductor: mirando a +Z, la izquierda es +X.
	LANE_X = table.freeze({ 12, 0, -12 }),
	LANE_START = 2, -- se empieza en el carril central
	ROAD_WIDTH = 36, -- LANE_COUNT * LANE_WIDTH (lo comprueba tests/integration): solo carriles, sin arcén
	ROAD_Y = 0.2, -- altura de la superficie: 0.2 sobre el suelo (Y = 0) para que no parpadee (z-fighting)
	CAR_WIDTH = 8, -- ancho máximo de cualquier coche, ruedas incluidas
	CAR_HEIGHT = 5,
	CAR_LENGTH = 14,
	TRUCK_WIDTH = 10,
	TRUCK_HEIGHT = 10,
	TRUCK_LENGTH = 30,
	PEDESTRIAN_WIDTH = 2,
	PEDESTRIAN_HEIGHT = 5,
	PEDESTRIAN_LENGTH = 2,
	-- Animales y objetos que cruzan, como los peatones. El largo es hacia donde miran: al cruzar va en X.
	DOG_WIDTH = 2,
	DOG_HEIGHT = 3,
	DOG_LENGTH = 4,
	COW_WIDTH = 4,
	COW_HEIGHT = 5,
	COW_LENGTH = 8,
	BALL_WIDTH = 3,
	BALL_HEIGHT = 3,
	BALL_LENGTH = 3,
	LANE_MARGIN = 2, -- hueco mínimo entre el coche centrado y cada borde de su carril
	HITBOX_INSET = 0.5, -- por cara: a cada dimensión de la parte se le resta 2 * HITBOX_INSET
	NEAR_MISS_DISTANCE = 6, -- separación estrictamente menor entre cajas, solo carril contiguo
	-- Lo que cruza no participa en NearMiss, ni durante transiciones: pasar cerca no debe dar premio.
	NEAR_MISS_KINDS = table.freeze({
		Car = true,
		Truck = true,
		Pedestrian = false,
		Dog = false,
		Cow = false,
		Ball = false,
	}),

	-- Contrato futuro de carretera infinita (solo datos; no genera ni mueve nada)
	SEGMENT_LENGTH = 120,
	SPAWN_AHEAD = 400, -- cubrir como mínimo esta distancia por delante; completar el último tramo
	RECYCLE_BEHIND = 60, -- reciclar cuando el FINAL del tramo esté más de esta distancia detrás
	WORLD_RECENTER_DISTANCE = 20000, -- recentrar al superar este Z local, conservando distancia lógica
	OBSTACLES_STATIC = true, -- ninguno avanza en Z; peatones, animales y objetos sí cruzan en X

	-- Densidad de obstáculos según la distancia (src/shared/Difficulty); la velocidad usa SPEED_RAMP_DISTANCE
	START_DENSITY = 0.2, -- de 0 (fácil) a 1 (difícil)
	MAX_DENSITY = 0.9, -- por debajo de 1 para que siempre quede un respiro entre filas
	DENSITY_RAMP_DISTANCE = 15000, -- sigue subiendo tras la velocidad máxima: algo más de 2 minutos sin chocar

	-- Anti-trampas (servidor)
	SPEED_TOLERANCE = 1.25, -- margen sobre MAX_SPEED antes de devolverte al checkpoint
	FALL_Y = -50, -- por debajo de esta altura, respawn
	FLIP_TIME = 2, -- segundos boca abajo antes de respawn

	-- Controles (contrato: docs/contratos.md). Táctil: deslizar a los lados fuera del móvil cambia de carril;
	-- deslizar arriba o abajo sobre el móvil pasa reels. La rueda del ratón también pasa reels.
	LANE_LEFT_KEYS = table.freeze({ Enum.KeyCode.A, Enum.KeyCode.Left }),
	LANE_RIGHT_KEYS = table.freeze({ Enum.KeyCode.D, Enum.KeyCode.Right }),
	REEL_PREV_KEY = Enum.KeyCode.W,
	REEL_NEXT_KEY = Enum.KeyCode.S,
	SWIPE_MIN = 40, -- píxeles mínimos para que un deslizamiento cuente
	LANE_INPUT_DEMO = false, -- solo desarrollo: true prueba los controles de carril con un sistema de mentira

	-- Móvil
	PHONE_KEY = Enum.KeyCode.F,
	LIKE_KEY = Enum.KeyCode.E,
	PHONE_BLUR = 24,
	PHONE_BENCH = false, -- solo desarrollo: true imprime el benchmark de clips (src/client/ClipBench) al entrar
}

return table.freeze(Config)
