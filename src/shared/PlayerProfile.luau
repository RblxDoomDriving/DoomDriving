--!strict
-- Perfil del jugador (DOO-9): forma de los datos, versión y valores iniciales.
-- Solo define la ficha; no conoce jugadores ni guarda nada. Cargar y guardar perfiles
-- corresponde al servidor (src/server/Profile), en el trabajo de Progresión y skins.
-- El perfil falso para pruebas vive en tests/support/PlayerProfileFake y no llega al juego publicado.
-- Está en ReplicatedStorage: el cliente puede leerlo, así que aquí no van secretos.
export type Profile = {
	version: number, -- versión del formato; súbela al cambiar los campos para poder migrar perfiles guardados
	coins: number,
	best: number, -- mejor puntaje (más alto es mejor); 0 = todavía sin récord
	ownedCars: { string }, -- ids de skins de coche que posee
	ownedPhones: { string }, -- ids de skins de teléfono que posee
	equippedCar: string,
	equippedPhone: string,
}

local PlayerProfile = {}

PlayerProfile.VERSION = 1
PlayerProfile.DEFAULT_CAR = "car_default"
PlayerProfile.DEFAULT_PHONE = "phone_default"

-- Perfil de un jugador nuevo. Devuelve tablas nuevas en cada llamada: una tabla compartida
-- haría que todos los jugadores nuevos tuvieran las mismas listas de skins.
function PlayerProfile.default(): Profile
	return {
		version = PlayerProfile.VERSION,
		coins = 0,
		best = 0,
		ownedCars = { PlayerProfile.DEFAULT_CAR },
		ownedPhones = { PlayerProfile.DEFAULT_PHONE },
		equippedCar = PlayerProfile.DEFAULT_CAR,
		equippedPhone = PlayerProfile.DEFAULT_PHONE,
	}
end

return table.freeze(PlayerProfile)
