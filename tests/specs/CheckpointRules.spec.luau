local rules = require(script.Parent.Parent.Source.CheckpointRules)

-- selene: allow(undefined_variable)
return function()
	describe("CheckpointRules.isValid", function()
		it("rechaza saltarse el checkpoint esperado", function()
			expect(rules.isValid(1, 0, 2, 10, 2)).to.equal(false)
		end)

		it("rechaza repetir un checkpoint anterior", function()
			expect(rules.isValid(2, 2, 1, 10, 2)).to.equal(false)
		end)

		it("rechaza llegar antes del tiempo mínimo", function()
			expect(rules.isValid(2, 10, 2, 11.49, 1.5)).to.equal(false)
		end)

		it("acepta exactamente el límite mínimo", function()
			expect(rules.isValid(2, 10, 2, 11.5, 1.5)).to.equal(true)
		end)

		it("acepta llegar después del límite", function()
			expect(rules.isValid(2, 10, 2, 20, 1.5)).to.equal(true)
		end)

		it("rechaza un instante anterior al último checkpoint", function()
			expect(rules.isValid(2, 10, 2, 9, 1.5)).to.equal(false)
		end)

		it("acepta un tiempo mínimo cero", function()
			expect(rules.isValid(1, 10, 1, 10, 0)).to.equal(true)
		end)

		it("permite validar una secuencia completa hasta la meta", function()
			local expected = 1
			local lastTime = 0
			for index, now in { 2, 5, 7 } do
				local minGap = ({ 2, 3, 2 })[index]
				expect(rules.isValid(expected, lastTime, index, now, minGap)).to.equal(true)
				expected += 1
				lastTime = now
			end
			expect(expected).to.equal(4)
		end)

		it("valida continuar tras respawn usando el tiempo reiniciado por el llamador", function()
			-- Prueba la regla, no el respawn real implementado en Race.
			expect(rules.isValid(2, 20, 2, 22.99, 3)).to.equal(false)
			expect(rules.isValid(2, 20, 2, 23, 3)).to.equal(true)
		end)
	end)
end
