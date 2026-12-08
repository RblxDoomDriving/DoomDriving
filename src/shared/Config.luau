--!strict
-- Constantes compartidas entre servidor y cliente.
local Config = {
	VERSION = "0.4.0",

	-- Coche del jugador: el de la plantilla Racing (ServerStorage.Templates.PlayerCar). Velocidad base y
	-- manejo vienen de Stats (mejoras); esto los ajusta encima.
	CAR_SPEED_MULT = 1,
	CAR_ACCEL = 40, -- mph/s (unidades de la plantilla)
	CAR_STEER = 0.3, -- cuánto giro se pierde a velocidad punta (0 = nada)
	CAR_GRIP = 1,
	CAR_CAMERA_CYCLES = 2, -- cambios de cámara al subir: 2 = interior (primera persona, fija)

	-- Conducción con ratón (PC): volante y palanca en 3D dentro del coche (client/Drive)
	-- Marchas: velocidad (fracción de la punta) a la que tira bien (min) y su tope (max)
	GEARS = { { min = 0, max = 0.4 }, { min = 0.22, max = 0.7 }, { min = 0.45, max = 1 } },

	-- Objetivo: repartir pedidos contra reloj mientras ves vídeos en el móvil (lo que más puntúa)
	START_TIME = 60, -- s iniciales
	DELIVERY_TIME = 20, -- s extra por entrega
	DELIVERY_COINS = 25,
	DELIVERY_POINTS = 100,
	DELIVERY_RADIUS = 20, -- studs al punto de entrega para que cuente
	DELIVERY_DIST = { 250, 700 }, -- distancia del siguiente pedido
	WATCH_TIME = 3, -- s con el móvil subido para que un vídeo cuente como visto
	WATCH_POINTS = 15, -- por vídeo visto (x2 a velocidad punta, x combo)

	-- Partida (vidas)
	INVULNERABLE_TIME = 2, -- s sin perder vidas tras un golpe
	HIT_SPEED = 15, -- velocidad relativa mínima contra coches para perder vida
	WALL_HIT_SPEED = 45, -- contra edificios hay que ir más rápido
	PED_HIT_SPEED = 10,
	NEAR_MISS_SPEED = 35,
	NEAR_MISS_RADIUS_MULT = 1,
	COMBO_TIME = 4, -- s que dura el combo sin sumar nada
	COMBO_MAX = 20, -- multiplicador máximo = 1 + 20 * 0.1 = x3
	COINS_PER_METER = 0.2,
	NEAR_MISS_COINS = 5,
	REVIVE_WINDOW = 8, -- s para comprar revivir tras perder
	NEXT_RUN_DELAY = 3,
	STUD_TO_METER = 0.28,

	-- Anti-trampas (servidor)
	SPEED_TOLERANCE = 1.25,
	LIKE_COOLDOWN = 0.35,
	LIKE_MIN_SPEED = 15,
	FALL_Y = -50,
	FLIP_TIME = 2,

	-- Ciudad y tráfico (ciudad generada por código: ligera para móvil)
	CITY_SEED = 7,
	GRID = 5, -- calles por eje
	BLOCK = 140,
	ROAD = 44,
	LANE_OFFSETS = { 5.5, 16.5 },
	NPC_CARS = 24, -- coches NPC en total, repartidos por los carriles
	NPC_SPEED = { 28, 42 },
	NPC_SPEED_MULT = 1,
	LIGHT_CYCLE = 12, -- s por fase de semáforo
	ALL_RED = 2,
	PEDS = 20,
	PED_SPEED = 9,

	-- Móvil y controles
	PHONE_KEY = Enum.KeyCode.F,
	LIKE_KEY = Enum.KeyCode.E,
	SHOP_KEY = Enum.KeyCode.T,
	RESET_KEY = Enum.KeyCode.R,
	RESET_COOLDOWN = 3, -- s entre recolocaciones del coche
	PHONE_BLUR = 18, -- mirando el móvil la carretera se ve muy borrosa: ese es el riesgo
	FOV_MAX = 98, -- campo de visión a velocidad punta (70 parado)
	DEV_KEY = Enum.KeyCode.F2, -- panel de desarrollo (solo Studio)

	-- Monetización: IDs del Creator Dashboard. 0 = desactivado (no se muestra).
	PRODUCTS = { Revive = 0, Coins500 = 0, Coins2500 = 0 },
	PRODUCT_COINS = { Coins500 = 500, Coins2500 = 2500 },
	GAMEPASS_X2 = 0,
}

return table.freeze(Config)
