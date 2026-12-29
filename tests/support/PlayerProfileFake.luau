--!strict
-- Perfil falso para pruebas (DOO-9). Está en tests/ y solo lo monta tests/unit.project.json, junto a
-- PlayerProfile: así no entra en el juego publicado y ningún módulo de src/ puede usarlo por error.
-- Uso: local profile = PlayerProfileFake.new({ coins = 7 })
local PlayerProfile = require(script.Parent.PlayerProfile)

local PlayerProfileFake = {}

-- Un jugador con progreso. `overrides` cambia solo los campos indicados.
-- No comprueba que el resultado sea coherente (p. ej. equipar un skin que no se posee): así también
-- sirve para probar cómo reacciona el resto del juego. Sí rechaza campos o tipos equivocados: serían un
-- error de la prueba, y sin avisar el fallo saldría lejos de su origen.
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
		elseif typeof(value) ~= typeof(profile[key]) then
			error(`{key} debe ser {typeof(profile[key])}, no {typeof(value)}`, 2)
		end
		profile[key] = if type(value) == "table" then table.clone(value) else value
	end
	return profile
end

return PlayerProfileFake
