local Config = require(script.Parent.Parent.Source.Config)
local ObstaclePatterns = require(script.Parent.Parent.Source.ObstaclePatterns)

local LENGTHS = { Car = Config.CAR_LENGTH, Truck = Config.TRUCK_LENGTH }
local LANES = Config.LANE_COUNT
local START_LANE = Config.LANE_START
local CAR_LENGTH = Config.CAR_LENGTH
-- Tiempos de mentira, en segundos: el contrato aún no fija cuánto tarda el cambio de carril (DOO-29).
local LANE_CHANGE_TIME = 0.4
local REACTION_TIME = 0.5
local RELAX_TIME = 1.5
local SPEEDS = { Config.INITIAL_SPEED, 90, Config.MAX_SPEED }
local DENSITIES = { 0, 0.25, 0.5, 0.75, 1 }
local ROWS = 1000 -- por cada combinación de velocidad y densidad
local EPSILON = 1e-6

-- Azar repetible en [0, 1), sin depender del Random del motor.
local function newRandom(seed)
	local state = seed
	return function()
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
end

local function newPatterns(seed, changes)
	local settings = {
		lengths = LENGTHS,
		laneCount = LANES,
		startLane = START_LANE,
		carLength = CAR_LENGTH,
		laneChangeTime = LANE_CHANGE_TIME,
		reactionTime = REACTION_TIME,
		relaxTime = RELAX_TIME,
		random = newRandom(seed or 1),
	}
	for key, value in changes or {} do
		settings[key] = value
	end
	return ObstaclePatterns.new(settings)
end

-- Comprobador independiente del generador: carriles libres de una fila y su obstáculo más largo.
local function inspect(row)
	local free, longest = {}, 0
	for lane = 1, LANES do
		free[lane] = true
	end
	for _, obstacle in row.obstacles do
		assert(free[obstacle.lane], `Carril inexistente o repetido: {obstacle.lane}`)
		free[obstacle.lane] = nil
		longest = math.max(longest, (assert(LENGTHS[obstacle.kind], "Kind desconocido")))
	end
	return free, longest
end

-- Cambios de carril que da tiempo a hacer entre dos filas, sin tocar ninguna y reaccionando antes.
local function changesInTime(gap, previousLongest, longest, speed)
	local clear = gap - previousLongest / 2 - longest / 2 - CAR_LENGTH
	return (clear / speed - REACTION_TIME) / LANE_CHANGE_TIME
end

-- Recorre filas y devuelve el primer problema, o nil si desde cualquier carril libre siempre hay salida.
-- arrivalSpeed(row): velocidad real del coche al llegar a la fila, si no es la misma que recibe el generador.
local function findTrap(patterns, rows, difficultyAt, arrivalSpeed)
	local free, longest = { [START_LANE] = true }, 0
	for index = 1, rows do
		local speed, density = difficultyAt(index)
		local row = patterns.next(speed, density)
		local nextFree, nextLongest = inspect(row)
		if #row.obstacles == 0 then
			return `fila {index}: sin obstáculos`
		elseif next(nextFree) == nil then
			return `fila {index}: bloquea los {LANES} carriles`
		end
		local changes = changesInTime(row.gap, longest, nextLongest, if arrivalSpeed then arrivalSpeed(row) else speed)
		for lane in free do
			local nearest = math.huge
			for target in nextFree do
				nearest = math.min(nearest, math.abs(target - lane))
			end
			if nearest > changes + EPSILON then
				return `fila {index}: desde el carril {lane} hacen falta {nearest} cambios y da tiempo a {changes}`
			end
		end
		free, longest = nextFree, nextLongest
	end
	return nil
end

-- Distancia y obstáculos medios por fila.
local function average(speed, density)
	local patterns = newPatterns(7)
	local gap, obstacles = 0, 0
	for _ = 1, ROWS do
		local row = patterns.next(speed, density)
		gap += row.gap / ROWS
		obstacles += #row.obstacles / ROWS
	end
	return gap, obstacles
end

-- selene: allow(undefined_variable)
return function()
	describe("ObstaclePatterns: siempre hay salida", function()
		for _, speed in SPEEDS do
			for _, density in DENSITIES do
				it(`{ROWS} filas a {speed} studs/s con densidad {density}`, function()
					local trap = findTrap(newPatterns(speed + density * 100), ROWS, function()
						return speed, density
					end)
					expect(trap).to.equal(nil)
				end)
			end
		end

		it("5000 filas con la dificultad subiendo durante la partida", function()
			local trap = findTrap(newPatterns(3), 5000, function(index)
				local progress = index / 5000
				return Config.INITIAL_SPEED + (Config.MAX_SPEED - Config.INITIAL_SPEED) * progress, progress
			end)
			expect(trap).to.equal(nil)
		end)

		it("hay salida aunque el coche acelere entre una fila y la siguiente", function()
			-- El generador recibe la velocidad en la fila anterior; el coche llega a la siguiente más rápido.
			for _, ramp in { Config.SPEED_RAMP_DISTANCE, 1000 } do
				local gain = (Config.MAX_SPEED - Config.INITIAL_SPEED) / ramp
				local function speedAt(z)
					return math.min(Config.INITIAL_SPEED + gain * z, Config.MAX_SPEED)
				end
				local z = 0
				local patterns = newPatterns(11, { speedGain = gain, maxSpeed = Config.MAX_SPEED })
				local trap = findTrap(patterns, 2000, function()
					return speedAt(z), 1
				end, function(row)
					z += row.gap
					return speedAt(z)
				end)
				expect(trap).to.equal(nil)
			end
		end)

		it("si cambiar de carril tarda más, deja más distancia", function()
			local quick, slow = newPatterns(5), newPatterns(5, { laneChangeTime = LANE_CHANGE_TIME * 2 })
			local quickTotal, slowTotal = 0, 0
			for _ = 1, 100 do
				quickTotal += quick.next(120, 1).gap
				slowTotal += slow.next(120, 1).gap
			end
			expect(slowTotal > quickTotal).to.equal(true)
		end)
	end)

	describe("ObstaclePatterns: dificultad", function()
		it("con más densidad hay más obstáculos por fila y las filas están más juntas", function()
			local lastGap, lastObstacles = math.huge, 0
			for _, density in DENSITIES do
				local gap, obstacles = average(90, density)
				expect(gap < lastGap).to.equal(true)
				expect(obstacles > lastObstacles).to.equal(true)
				lastGap, lastObstacles = gap, obstacles
			end
		end)

		it("el tiempo de más separa las filas fáciles y no las más difíciles", function()
			for _, density in { 0, 0.5, 1 } do
				local tight, loose = newPatterns(5, { relaxTime = 1 }), newPatterns(5, { relaxTime = 3 })
				for _ = 1, 50 do
					local extra = loose.next(100, density).gap - tight.next(100, density).gap
					expect(extra).to.be.near(100 * 2 * (1 - density), EPSILON)
				end
			end
		end)

		it("recorta la densidad a los topes 0 y 1", function()
			for _, case in { { -3, 0 }, { 8, 1 } } do
				local out, limit = newPatterns(9), newPatterns(9)
				for _ = 1, 50 do
					local a, b = out.next(90, case[1]), limit.next(90, case[2])
					expect(a.gap).to.equal(b.gap)
					expect(#a.obstacles).to.equal(#b.obstacles)
				end
			end
		end)
	end)

	describe("ObstaclePatterns: variedad", function()
		it("usa todos los carriles y todos los tipos, y deja libre cada carril alguna vez", function()
			local patterns = newPatterns(11)
			local used, kinds, onlyFree = {}, {}, {}
			for _ = 1, ROWS do
				local row = patterns.next(90, 0.5)
				for _, obstacle in row.obstacles do
					used[obstacle.lane] = true
					kinds[obstacle.kind] = true
				end
				if #row.obstacles == LANES - 1 then
					onlyFree[next((inspect(row)))] = true
				end
			end
			for lane = 1, LANES do
				expect(used[lane]).to.equal(true)
				expect(onlyFree[lane]).to.equal(true)
			end
			for kind in LENGTHS do
				expect(kinds[kind]).to.equal(true)
			end
		end)

		it("el mismo azar da los mismos patrones", function()
			local a, b = newPatterns(13), newPatterns(13)
			for _ = 1, 100 do
				local rowA, rowB = a.next(90, 0.5), b.next(90, 0.5)
				expect(#rowA.obstacles > 0).to.equal(true)
				expect(rowA.gap).to.equal(rowB.gap)
				expect(#rowA.obstacles).to.equal(#rowB.obstacles)
				for i, obstacle in rowA.obstacles do
					expect(obstacle.kind).to.equal(rowB.obstacles[i].kind)
					expect(obstacle.lane).to.equal(rowB.obstacles[i].lane)
				end
			end
		end)
	end)

	describe("ObstaclePatterns: datos inválidos", function()
		it("rechaza una carretera de un solo carril, donde no puede haber salida", function()
			expect(function()
				newPatterns(1, { laneCount = 1, startLane = 1 })
			end).to.throw()
		end)

		it("rechaza un carril de salida que no existe", function()
			expect(function()
				newPatterns(1, { startLane = 4 })
			end).to.throw()
		end)

		it("rechaza no tener tipos de obstáculo", function()
			expect(function()
				newPatterns(1, { lengths = {} })
			end).to.throw()
		end)

		it("rechaza una velocidad que no sea positiva", function()
			expect(function()
				newPatterns().next(0, 0.5)
			end).to.throw()
		end)

		it("rechaza velocidades y densidades que no sean números finitos", function()
			for _, case in { { 0 / 0, 0.5 }, { math.huge, 0.5 }, { 90, 0 / 0 }, { 90, math.huge }, { 90, -math.huge } } do
				expect(function()
					newPatterns().next(case[1], case[2])
				end).to.throw()
			end
		end)

		it("rechaza una aceleración con la que la distancia no tendría fin", function()
			expect(function()
				newPatterns(1, { speedGain = 5 }).next(90, 0.5)
			end).to.throw()
		end)
	end)
end
