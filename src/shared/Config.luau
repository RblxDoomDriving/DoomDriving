--!strict
-- Constantes compartidas entre servidor y cliente.
local Config = {
	VERSION = "0.2.0",

	-- Conducción (se ajustan probando en Studio)
	MAX_SPEED = 120, -- studs/s
	WHEEL_RADIUS = 2,
	MOTOR_TORQUE = 60000,
	MOTOR_ACCEL = 40, -- rad/s²: las ruedas ganan velocidad poco a poco (sin esto patinan y el coche trompea)
	COAST_TORQUE = 500, -- par al soltar el acelerador: el coche rueda en vez de frenar en seco
	MAX_STEER = 45, -- grados
	DRIVE_SIGN = -1, -- shortcut: si el coche va marcha atrás con W, cambiar a 1
	STEER_SIGN = -1, -- shortcut: si gira al revés, cambiar a 1

	-- Anti-trampas (servidor)
	SPEED_TOLERANCE = 1.25, -- margen sobre MAX_SPEED antes de devolverte al checkpoint
	FALL_Y = -50, -- por debajo de esta altura, respawn

	-- Móvil
	PHONE_KEY = Enum.KeyCode.F,
	LIKE_KEY = Enum.KeyCode.E,
	PHONE_BLUR = 24,
}

return table.freeze(Config)
