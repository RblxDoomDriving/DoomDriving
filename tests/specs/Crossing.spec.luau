-- Cruce de peatones, animales y objetos: posición, aviso y carril que ocupa en cada momento.
local Crossing = require(script.Parent.Parent.Source.Crossing)

local LANE_X = { 12, 0, -12 }
local LEFT, RIGHT = 0, 4 -- bordes de la calzada
local SPEED, WARNING = 12, 1.5
local EPSILON = 1e-6

local function newPath(from, to)
	return {
		fromX = Crossing.xOf(LANE_X, from),
		toX = Crossing.xOf(LANE_X, to),
		laneX = LANE_X,
		speed = SPEED,
		warning = WARNING,
	}
end

-- selene: allow(undefined_variable)
return function()
	describe("Crossing.xOf", function()
		it("da el centro de cada carril", function()
			for lane, x in LANE_X do
				expect(Crossing.xOf(LANE_X, lane)).to.equal(x)
			end
		end)

		it("0 y el siguiente al último carril son los bordes, un carril más allá de la calzada", function()
			expect(Crossing.xOf(LANE_X, LEFT)).to.equal(24)
			expect(Crossing.xOf(LANE_X, RIGHT)).to.equal(-24)
		end)

		it("rechaza lo que no es un carril ni un borde", function()
			for _, bad in { -1, 5, 1.5, 0 / 0, math.huge, "1" } :: { any } do
				expect(function()
					Crossing.xOf(LANE_X, bad)
				end).to.throw()
			end
		end)
	end)

	describe("Crossing.laneAt", function()
		it("es el carril con el centro más cercano, también fuera de la calzada", function()
			for x, lane in { [24] = 1, [12] = 1, [6.1] = 1, [5.9] = 2, [0] = 2, [-5.9] = 2, [-6.1] = 3, [-24] = 3 } do
				expect(Crossing.laneAt(LANE_X, x)).to.equal(lane)
			end
		end)

		it("en empate gana el carril de menor índice, como en el contrato", function()
			expect(Crossing.laneAt(LANE_X, 6)).to.equal(1)
			expect(Crossing.laneAt(LANE_X, -6)).to.equal(2)
		end)
	end)

	describe("Crossing.at", function()
		it("durante el aviso no se mueve del borde", function()
			local path = newPath(LEFT, RIGHT)
			for _, elapsed in { 0, 0.5, WARNING - 0.01 } do
				local state = Crossing.at(path, elapsed)
				expect(state.phase).to.equal("Warning")
				expect(state.x).to.equal(24)
			end
		end)

		it("después del aviso avanza a su velocidad, en los dos sentidos", function()
			local right = Crossing.at(newPath(LEFT, RIGHT), WARNING + 1)
			expect(right.phase).to.equal("Moving")
			expect(right.x).to.be.near(24 - SPEED, EPSILON)
			local left = Crossing.at(newPath(RIGHT, LEFT), WARNING + 1)
			expect(left.phase).to.equal("Moving")
			expect(left.x).to.be.near(-24 + SPEED, EPSILON)
		end)

		it("al llegar se queda en el otro lado, por mucho tiempo que pase", function()
			local arrival = WARNING + 48 / SPEED
			for _, elapsed in { arrival, arrival + 0.01, 1e6 } do
				local state = Crossing.at(newPath(LEFT, RIGHT), elapsed)
				expect(state.phase).to.equal("Done")
				expect(state.x).to.equal(-24)
				expect(state.lane).to.equal(3)
			end
		end)

		it("dice qué carril ocupa en cada momento al cruzar hacia la derecha", function()
			local path = newPath(LEFT, RIGHT)
			-- segundos desde que echa a andar → carril. A 1,5 s y 2,5 s está justo en la raya (X = 6 y X = -6).
			for _, case in { { 0, 1 }, { 1, 1 }, { 1.5, 1 }, { 1.6, 2 }, { 2, 2 }, { 2.5, 2 }, { 2.6, 3 }, { 4, 3 } } do
				expect(Crossing.at(path, WARNING + case[1]).lane).to.equal(case[2])
			end
		end)

		it("dice qué carril ocupa en cada momento al cruzar hacia la izquierda", function()
			local path = newPath(RIGHT, LEFT)
			for _, case in { { 0, 3 }, { 1, 3 }, { 1.4, 3 }, { 1.5, 2 }, { 2, 2 }, { 2.4, 2 }, { 2.5, 1 }, { 4, 1 } } do
				expect(Crossing.at(path, WARNING + case[1]).lane).to.equal(case[2])
			end
		end)

		it("a 60 pasos por segundo pasa por todos los carriles, en orden y sin volver atrás", function()
			local path = newPath(LEFT, RIGHT)
			local lanes, last = {}, math.huge
			for step = 0, 60 * 6 do
				local state = Crossing.at(path, step / 60)
				expect(state.x <= last).to.equal(true)
				last = state.x
				if lanes[#lanes] ~= state.lane then
					table.insert(lanes, state.lane)
				end
			end
			expect(table.concat(lanes, ",")).to.equal("1,2,3")
		end)

		it("también cruza solo de un carril a otro", function()
			local path = newPath(1, 2)
			expect(Crossing.at(path, 0).x).to.equal(12)
			expect(Crossing.at(path, 0).lane).to.equal(1)
			local done = Crossing.at(path, 60)
			expect(done.phase).to.equal("Done")
			expect(done.x).to.equal(0)
			expect(done.lane).to.equal(2)
		end)
	end)
end
