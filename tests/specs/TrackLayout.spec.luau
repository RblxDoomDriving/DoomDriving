local Source = script.Parent.Parent.Source

local LENGTHS = { Car = 14, Truck = 30 }
local CAR_LENGTH = 14
local LANE_COUNT = 3
local START_LANE = 2
local RAMP = { from = 650, to = 790 }
local CHECKPOINTS = { 200, 400, 600, 850, 1000 }

local function layout(seed, laneCount, startLane)
	local clear = { RAMP }
	for _, z in CHECKPOINTS do
		table.insert(clear, { from = z - CAR_LENGTH, to = z + CAR_LENGTH, lane = START_LANE })
	end
	local state = seed
	return require(Source.TrackLayout).obstacles({
		random = function()
			state = (state * 16807) % 2147483647
			return state / 2147483647
		end,
		laneCount = laneCount or LANE_COUNT,
		startLane = startLane or START_LANE,
		lengths = LENGTHS,
		from = 80,
		to = 1150,
		step = 45,
		doubleFrom = 900,
		clear = clear,
	})
end

-- Agrupa por fila: { z, half (medio largo del más largo), taken = { [carril] = true }, count }.
local function rowsOf(obstacles)
	local rows = {}
	for _, o in obstacles do
		local row = rows[#rows]
		if not row or row.z ~= o.z then
			row = { z = o.z, half = 0, taken = {}, count = 0 }
			table.insert(rows, row)
		end
		row.half = math.max(row.half, LENGTHS[o.kind] / 2)
		row.taken[o.lane] = true
		row.count += 1
	end
	return rows
end

local function touches(o, zone)
	local half = LENGTHS[o.kind] / 2
	return o.z + half > zone.from and o.z - half < zone.to
end

-- selene: allow(undefined_variable)
return function()
	describe("TrackLayout", function()
		it("coloca carros y camiones en carriles válidos", function()
			local kinds = {}
			local obstacles = layout(42)
			expect(#obstacles > 10).to.equal(true)
			for _, o in obstacles do
				kinds[o.kind] = true
				expect(LENGTHS[o.kind]).to.be.ok()
				expect(o.lane >= 1 and o.lane <= LANE_COUNT and o.lane % 1 == 0).to.equal(true)
				expect(o.z >= 80 and o.z <= 1150).to.equal(true)
			end
			expect(kinds.Car).to.equal(true)
			expect(kinds.Truck).to.equal(true)
		end)

		it("da la misma pista con la misma semilla", function()
			local a, b = layout(42), layout(42)
			expect(#a).to.equal(#b)
			for i, o in a do
				expect(o.kind).to.equal(b[i].kind)
				expect(o.lane).to.equal(b[i].lane)
				expect(o.z).to.equal(b[i].z)
			end
		end)

		it("nunca bloquea todos los carriles y pone dos por fila al final", function()
			local double = false
			for seed = 1, 20 do
				for _, row in rowsOf(layout(seed)) do
					expect(row.count < LANE_COUNT).to.equal(true)
					if row.count == 2 then
						expect(row.z > 900).to.equal(true)
						double = true
					end
				end
			end
			expect(double).to.equal(true)
		end)

		it("deja libres la rampa y el carril donde reaparece el carro", function()
			for seed = 1, 20 do
				for _, o in layout(seed) do
					expect(touches(o, RAMP)).to.equal(false)
					if o.lane == START_LANE then
						for _, z in CHECKPOINTS do
							expect(touches(o, { from = z - CAR_LENGTH, to = z + CAR_LENGTH })).to.equal(false)
						end
					end
				end
			end
		end)

		it("no se sale de los carriles con otra salida u otro número de carriles", function()
			for _, case in { { 3, 1 }, { 3, 3 }, { 5, 5 }, { 2, 1 } } do
				local laneCount, startLane = case[1], case[2]
				for seed = 1, 20 do
					local obstacles = layout(seed, laneCount, startLane)
					expect(#obstacles > 0).to.equal(true)
					for _, row in rowsOf(obstacles) do
						expect(row.count < laneCount).to.equal(true)
					end
					for _, o in obstacles do
						expect(o.lane >= 1 and o.lane <= laneCount).to.equal(true)
					end
				end
			end
		end)

		it("calcula hasta dónde llega el salto de una rampa", function()
			local TrackLayout = require(Source.TrackLayout)
			-- Rampa de 6 de alto y 40 de largo a 120 studs/s con la gravedad de Roblox: unos 42 studs.
			local reach = TrackLayout.jumpReach(120, 6, 40, 196.2)
			expect(reach > 41 and reach < 43).to.equal(true)
			expect(TrackLayout.jumpReach(60, 6, 40, 196.2) < reach).to.equal(true)
		end)

		it("el hueco de la pista se salta sin ir a la velocidad máxima", function()
			local TrackLayout = require(Source.TrackLayout)
			local Config = require(Source.Config)
			local ramp = TrackLayout.RAMP
			-- A tres cuartos de la velocidad máxima el carro entero pasa el hueco: el centro llega medio carro más allá.
			local reach = TrackLayout.jumpReach(0.75 * Config.MAX_SPEED, ramp.height, ramp.length, 196.2)
			expect(reach >= ramp.gap + Config.CAR_LENGTH / 2).to.equal(true)
		end)

		it(
			"desde cualquier carril libre de una fila se llega a uno libre de la siguiente con un solo cambio",
			function()
				for seed = 1, 50 do
					local rows = rowsOf(layout(seed))
					for i = 2, #rows do
						local a, b = rows[i - 1], rows[i]
						for lane = 1, LANE_COUNT do
							if not a.taken[lane] then
								local near = not b.taken[lane]
									or (lane > 1 and not b.taken[lane - 1])
									or (lane < LANE_COUNT and not b.taken[lane + 1])
								if not near then
									error(
										`semilla {seed}: del carril {lane} en Z {a.z} no se llega a uno libre en Z {b.z}`
									)
								end
							end
						end
					end
				end
			end
		)

		it("deja sitio para cambiar de carril entre dos filas sin carril libre en común", function()
			for seed = 1, 20 do
				local rows = rowsOf(layout(seed))
				for i = 2, #rows do
					local a, b = rows[i - 1], rows[i]
					local shared = false
					for lane = 1, LANE_COUNT do
						shared = shared or (not a.taken[lane] and not b.taken[lane])
					end
					local gap = (b.z - b.half) - (a.z + a.half)
					expect(shared or gap >= 2 * CAR_LENGTH).to.equal(true)
				end
			end
		end)
	end)
end
