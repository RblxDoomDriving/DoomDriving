local PlayerProfile = require(script.Parent.Parent.Source.PlayerProfile)
local PlayerProfileFake = require(script.Parent.Parent.Source.PlayerProfileFake)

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
	describe("PlayerProfileFake.new", function()
		it("devuelve un perfil con progreso, distinto del inicial", function()
			local profile = PlayerProfileFake.new()
			expect(profile.version).to.equal(PlayerProfile.VERSION)
			expect(profile.coins > 0).to.equal(true)
			expect(profile.best > 0).to.equal(true)
			expect(#profile.ownedCars > 1).to.equal(true)
			expect(#profile.ownedPhones > 1).to.equal(true)
		end)

		it("mantiene lo equipado entre los skins que posee", function()
			local profile = PlayerProfileFake.new()
			expect(contains(profile.ownedCars, profile.equippedCar)).to.equal(true)
			expect(contains(profile.ownedPhones, profile.equippedPhone)).to.equal(true)
		end)

		it("permite cambiar solo los campos indicados", function()
			local profile = PlayerProfileFake.new({ coins = 7 })
			expect(profile.coins).to.equal(7)
			expect(profile.best).to.equal(PlayerProfileFake.new().best)
		end)

		it("copia las listas recibidas en vez de guardarlas", function()
			local cars = { PlayerProfile.DEFAULT_CAR }
			local profile = PlayerProfileFake.new({ ownedCars = cars })
			table.insert(cars, "test_car")
			expect(#profile.ownedCars).to.equal(1)
		end)

		it("rechaza campos que no existen en el perfil", function()
			expect(function()
				PlayerProfileFake.new({ ownedSkins = {} })
			end).to.throw()
		end)

		it("rechaza valores de otro tipo que el del campo", function()
			for _, overrides in { { coins = "7" }, { ownedCars = "car_default" }, { equippedCar = 1 } } :: { any } do
				expect(function()
					PlayerProfileFake.new(overrides)
				end).to.throw()
			end
		end)

		it("permite un perfil incoherente si los tipos son correctos", function()
			local profile = PlayerProfileFake.new({ equippedCar = "coche_que_no_posee" })
			expect(contains(profile.ownedCars, profile.equippedCar)).to.equal(false)
		end)
	end)

	it("no forma parte del módulo real", function()
		expect((PlayerProfile :: any).fake).to.equal(nil)
	end)
end
