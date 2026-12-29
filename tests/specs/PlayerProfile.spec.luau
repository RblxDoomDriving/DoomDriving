local PlayerProfile = require(script.Parent.Parent.Source.PlayerProfile)

local function contains(list, value)
	for _, item in list do
		if item == value then
			return true
		end
	end
	return false
end

-- selene: allow(undefined_variable)
return function()
	describe("PlayerProfile.default", function()
		it("crea un perfil nuevo con la versión actual y sin progreso", function()
			local profile = PlayerProfile.default()
			expect(profile.version).to.equal(PlayerProfile.VERSION)
			expect(profile.coins).to.equal(0)
			expect(profile.best).to.equal(0)
		end)

		it("equipa el coche y el teléfono iniciales", function()
			local profile = PlayerProfile.default()
			expect(profile.equippedCar).to.equal(PlayerProfile.DEFAULT_CAR)
			expect(profile.equippedPhone).to.equal(PlayerProfile.DEFAULT_PHONE)
		end)

		it("posee solo el coche y el teléfono iniciales, en listas separadas", function()
			local profile = PlayerProfile.default()
			expect(#profile.ownedCars).to.equal(1)
			expect(#profile.ownedPhones).to.equal(1)
			expect(contains(profile.ownedCars, profile.equippedCar)).to.equal(true)
			expect(contains(profile.ownedPhones, profile.equippedPhone)).to.equal(true)
		end)

		it("no comparte las listas de skins entre dos perfiles", function()
			local first = PlayerProfile.default()
			local second = PlayerProfile.default()
			table.insert(first.ownedCars, "test_car")
			table.insert(first.ownedPhones, "test_phone")
			expect(contains(second.ownedCars, "test_car")).to.equal(false)
			expect(contains(second.ownedPhones, "test_phone")).to.equal(false)
			expect(#PlayerProfile.default().ownedCars).to.equal(1)
		end)

		it("no mezcla las dos listas en una misma tabla", function()
			local profile = PlayerProfile.default()
			table.insert(profile.ownedCars, "test_car")
			expect(contains(profile.ownedPhones, "test_car")).to.equal(false)
		end)
	end)

	it("no deja cambiar la versión ni los valores iniciales", function()
		expect(table.isfrozen(PlayerProfile)).to.equal(true)
	end)
end
