local PhoneRules = require(script.Parent.Parent.Source.PhoneRules)
local UIIcons = require(script.Parent.Parent.Source.UIIcons)

-- selene: allow(undefined_variable)
return function()
	describe("PhoneRules.likeView", function()
		it("sin like muestra el corazón vacío en blanco", function()
			local view = PhoneRules.likeView(false, 128400)
			expect(view.image).to.equal(UIIcons.Heart)
			expect(table.concat(view.color, ",")).to.equal("255,255,255")
		end)

		it("con like muestra el corazón relleno en rojo", function()
			local view = PhoneRules.likeView(true, 128400)
			expect(view.image).to.equal(UIIcons.HeartFilled)
			expect(table.concat(view.color, ",")).to.equal("254,44,85")
		end)

		it("sin like el contador es el del clip", function()
			expect(PhoneRules.likeView(false, 128400).count).to.equal(128400)
		end)

		it("con like el contador suma el del jugador", function()
			expect(PhoneRules.likeView(true, 128400).count).to.equal(128401)
		end)
	end)

	describe("PhoneRules.shouldStep", function()
		it("con el móvil subido anima todos los frames", function()
			expect(PhoneRules.shouldStep(true, 10, 99)).to.equal(true)
		end)

		it("bajado no anima antes de que toque", function()
			expect(PhoneRules.shouldStep(false, 10, 10.01)).to.equal(false)
		end)

		it("bajado anima justo cuando toca", function()
			expect(PhoneRules.shouldStep(false, 10, 10)).to.equal(true)
		end)

		it("bajado, el siguiente paso toca 1/15 s después", function()
			expect(PhoneRules.nextStep(10)).to.be.near(10 + 1 / 15, 1e-9)
		end)

		it("bajado anima como mucho 15 veces por segundo aunque el juego vaya a 100 fps", function()
			local steps, nextStep = 0, 0
			for frame = 0, 99 do
				local now = frame / 100
				if PhoneRules.shouldStep(false, now, nextStep) then
					nextStep = PhoneRules.nextStep(now)
					steps += 1
				end
			end
			expect(steps <= 15).to.equal(true)
			expect(steps >= 12).to.equal(true)
		end)
	end)

	describe("PhoneRules.wrap", function()
		it("avanza al clip siguiente", function()
			expect(PhoneRules.wrap(1, 1, 6)).to.equal(2)
		end)

		it("del último vuelve al primero", function()
			expect(PhoneRules.wrap(6, 1, 6)).to.equal(1)
		end)

		it("del primero retrocede al último", function()
			expect(PhoneRules.wrap(1, -1, 6)).to.equal(6)
		end)

		it("con un solo clip se queda en él", function()
			expect(PhoneRules.wrap(1, 1, 1)).to.equal(1)
			expect(PhoneRules.wrap(1, -1, 1)).to.equal(1)
		end)
	end)
end
