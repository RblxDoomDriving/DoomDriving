-- Escena de prueba (tests/scene): el avance del jugador de mentira y la lista de obstáculos inicial.
local Config = require(script.Parent.Parent.Source.Config)
local Contracts = require(script.Parent.Parent.Source.Contracts)
local Difficulty = require(script.Parent.Parent.Source.Difficulty)
local FakePlayer = require(script.Parent.Parent.Source.FakePlayer)
local Layout = require(script.Parent.Parent.Source.SceneLayout)

local LENGTHS = { Car = Config.CAR_LENGTH, Truck = Config.TRUCK_LENGTH, Pedestrian = Config.PEDESTRIAN_LENGTH }

local function newPlayer(length)
	return FakePlayer.new({
		length = length,
		laneCount = Config.LANE_COUNT,
		startLane = Config.LANE_START,
		speedAt = function(distance)
			return (Difficulty.at(distance, Config))
		end,
	})
end

-- selene: allow(undefined_variable)
return function()
	describe("FakePlayer", function()
		it("sale del inicio, en el carril de salida y a la velocidad inicial de Config", function()
			local state = newPlayer(600).state()
			expect(state.z).to.equal(0)
			expect(state.lane).to.equal(Config.LANE_START)
			expect(state.speed).to.equal(Config.INITIAL_SPEED)
		end)

		it("avanza según su velocidad y el tiempo", function()
			local player = newPlayer(600)
			player.step(0.5)
			expect(player.state().z).to.be.near(Config.INITIAL_SPEED * 0.5, 1e-6)
		end)

		it("al acabar el tramo vuelve al inicio sin perder la distancia recorrida", function()
			local player = newPlayer(100)
			player.step(2)
			expect(player.state().distance).to.be.near(120, 1e-6)
			expect(player.state().z).to.be.near(20, 1e-6)
			expect(player.state().lap).to.equal(1)
		end)

		it("acelera con la distancia total hasta la velocidad máxima de Config", function()
			local player = newPlayer(600)
			for _ = 1, 60 * 90 do
				player.step(1 / 60)
			end
			expect(player.state().distance > Config.SPEED_RAMP_DISTANCE).to.equal(true)
			expect(player.state().speed).to.equal(Config.MAX_SPEED)
		end)

		it("cambia al carril pedido y no se sale de la carretera", function()
			local player = newPlayer(600)
			for asked, expected in { [1] = 1, [3] = 3, [0] = 1, [9] = Config.LANE_COUNT } do
				player.setLane(asked)
				expect(player.state().lane).to.equal(expected)
			end
		end)

		it("ignora un carril que no es un número entero", function()
			local player = newPlayer(600)
			player.setLane(1)
			for _, bad in { "3", 2.5, 0 / 0, math.huge, true } :: { any } do
				player.setLane(bad)
				expect(player.state().lane).to.equal(1)
			end
			player.setLane(nil)
			expect(player.state().lane).to.equal(1)
		end)

		it("reiniciar lo devuelve al inicio y a su carril", function()
			local player = newPlayer(600)
			player.setLane(3)
			player.step(3)
			player.reset()
			expect(player.state().distance).to.equal(0)
			expect(player.state().lane).to.equal(Config.LANE_START)
		end)
	end)

	describe("Layout de la escena", function()
		it("solo usa tipos y carriles que existen", function()
			expect(#Layout.obstacles > 0).to.equal(true)
			for _, o in Layout.obstacles do
				expect(table.find(Layout.KINDS, o.kind) ~= nil).to.equal(true)
				expect(Config.LANE_X[o.lane] ~= nil).to.equal(true)
			end
		end)

		it("cada obstáculo cabe entero en el tramo y ninguno pisa a otro", function()
			for i, o in Layout.obstacles do
				local half = LENGTHS[o.kind] / 2
				expect(o.z - half >= 0 and o.z + half <= Layout.LENGTH).to.equal(true)
				for j, other in Layout.obstacles do
					if i ~= j and o.lane == other.lane then
						expect(math.abs(o.z - other.z) >= half + LENGTHS[other.kind] / 2).to.equal(true)
					end
				end
			end
		end)

		it("solo hace cruzar tipos del contrato, y ninguno da premio por pasar cerca", function()
			local kinds = string.split(Contracts.Obstacle.Attributes.Kind, "|")
			expect(#Layout.CROSSERS > 0).to.equal(true)
			for _, kind in Layout.CROSSERS do
				expect(table.find(kinds, kind) ~= nil).to.equal(true)
				expect(Config.NEAR_MISS_KINDS[kind]).to.equal(false)
			end
		end)

		it("deja pasar: ninguna fila cierra todos los carriles", function()
			local rows = {}
			for _, o in Layout.obstacles do
				rows[o.z] = (rows[o.z] or 0) + 1
				expect(rows[o.z] < Config.LANE_COUNT).to.equal(true)
			end
		end)
	end)
end
