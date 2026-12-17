--!strict
-- Perfil falso para pruebas (DOO-9). Separado de PlayerProfile para que el módulo real contenga
-- solo lo que usa el juego: nada de aquí debe llamarse en una partida de verdad.
-- Uso: local profile = PlayerProfileFake.new({ coins = 7 })
local PlayerProfile = require(script.Parent.PlayerProfile)

local PlayerProfileFake = {}

-- Un jugador con progreso. `overrides` cambia solo los campos indicados.
-- No comprueba que el resultado sea coherente (p. ej. equipar un skin que no se posee): así también
-- sirve para probar cómo reacciona el resto del juego ante perfiles inválidos.
function PlayerProfileFake.new(overrides: { [string]: any }?): PlayerProfile.Profile
	local profile: any = {
		version = PlayerProfile.VERSION,
		coins = 1250,
		best = 3400,
		ownedCars = { PlayerProfile.DEFAULT_CAR, "fake_car" },
		ownedPhones = { PlayerProfile.DEFAULT_PHONE, "fake_phone" },
		equippedCar = "fake_car",
		equippedPhone = "fake_phone",
	}
	for key, value in overrides or {} do
		if profile[key] == nil then
			error(`Campo desconocido en el perfil: {key}`, 2)
		end
		profile[key] = if type(value) == "table" then table.clone(value) else value
	end
	return profile
end

return PlayerProfileFake
