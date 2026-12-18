local Config = require(script.Parent.Parent.Source.Config)
local Difficulty = require(script.Parent.Parent.Source.Difficulty)

-- Valores propios de la prueba, para comprobar la curva sin depender de los del juego.
local CURVE = {
	INITIAL_SPEED = 50,
	MAX_SPEED = 110,
	SPEED_RAMP_DISTANCE = 1000,
	START_DENSITY = 0.1,
	MAX_DENSITY = 0.7,
	DENSITY_RAMP_DISTANCE = 2000,
}
local EPSILON = 1e-9

-- selene: allow(undefined_variable)
return function()
	describe("Difficulty.at", function()
		it("empieza con la velocidad y la densidad iniciales", function()
			local speed, density = Difficulty.at(0, CURVE)
			expect(speed).to.equal(50)
			expect(density).to.equal(0.1)
		end)

		it("cada una sube en línea recta con su propia distancia", function()
			local speed, density = Difficulty.at(500, CURVE)
			expect(speed).to.be.near(80, EPSILON)
			expect(density).to.be.near(0.25, EPSILON)
			speed, density = Difficulty.at(1000, CURVE)
			expect(speed).to.equal(110)
			expect(density).to.be.near(0.4, EPSILON)
		end)

		it("no pasa de los topes por muy lejos que se llegue", function()
			for _, distance in { 2000, 2001, 20000, 1e6, 1e12, math.huge } do
				local speed, density = Difficulty.at(distance, CURVE)
				expect(speed).to.equal(110)
				expect(density).to.equal(0.7)
			end
		end)

		it("con una distancia que no es un número usa los valores iniciales", function()
			local speed, density = Difficulty.at(0 / 0, CURVE)
			expect(speed).to.equal(50)
			expect(density).to.equal(0.1)
		end)

		it("por detrás de la salida usa los valores iniciales", function()
			local speed, density = Difficulty.at(-200, CURVE)
			expect(speed).to.equal(50)
			expect(density).to.equal(0.1)
		end)
	end)

	describe("Difficulty.at con los valores de Config", function()
		it("da las velocidades de docs/contratos.md", function()
			for distance, expected in { [0] = 60, [1250] = 75, [2500] = 90, [3750] = 105, [5000] = 120, [9000] = 120 } do
				local speed = Difficulty.at(distance, Config)
				expect(speed).to.be.near(expected, EPSILON)
			end
		end)

		it("la densidad va de START_DENSITY a MAX_DENSITY, siempre entre 0 y 1", function()
			expect(Config.START_DENSITY >= 0 and Config.START_DENSITY < Config.MAX_DENSITY).to.equal(true)
			expect(Config.MAX_DENSITY <= 1).to.equal(true)
			local _, first = Difficulty.at(0, Config)
			local _, last = Difficulty.at(Config.DENSITY_RAMP_DISTANCE, Config)
			expect(first).to.equal(Config.START_DENSITY)
			expect(last).to.equal(Config.MAX_DENSITY)
		end)

		it("no baja nunca y llega al máximo entre los 2 y los 5 minutos de una partida", function()
			local lastSpeed, lastDensity, seconds, topAt = 0, 0, 0, nil
			for distance = 0, 50000, 10 do
				local speed, density = Difficulty.at(distance, Config)
				expect(speed >= lastSpeed and density >= lastDensity).to.equal(true)
				if not topAt and speed == Config.MAX_SPEED and density == Config.MAX_DENSITY then
					topAt = seconds
				end
				seconds += 10 / speed
				lastSpeed, lastDensity = speed, density
			end
			expect(topAt ~= nil and topAt >= 120 and topAt <= 300).to.equal(true)
		end)
	end)
end
