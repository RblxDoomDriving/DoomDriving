local config = require(script.Parent.Parent.Source.Config)

-- selene: allow(undefined_variable)
return function()
	describe("Config: contratos de carretera infinita", function()
		it("fija las distancias de generacion, reciclado y recentrado", function()
			expect(config.SEGMENT_LENGTH).to.equal(120)
			expect(config.SPAWN_AHEAD).to.equal(400)
			expect(config.RECYCLE_BEHIND).to.equal(60)
			expect(config.WORLD_RECENTER_DISTANCE).to.equal(20000)
		end)

		it("define una progresion de 60 a 120 durante 5000 studs", function()
			expect(config.INITIAL_SPEED).to.equal(60)
			expect(config.MAX_SPEED).to.equal(120)
			expect(config.SPEED_RAMP_DISTANCE).to.equal(5000)
			expect(config.INITIAL_SPEED > 0 and config.INITIAL_SPEED < config.MAX_SPEED).to.equal(true)
		end)

		it("fija las dimensiones ancho, alto y largo", function()
			local sizes = {
				{ "CAR", 8, 5, 14 },
				{ "TRUCK", 10, 10, 30 },
				{ "PEDESTRIAN", 2, 5, 2 },
				{ "DOG", 2, 3, 4 },
				{ "COW", 4, 5, 8 },
				{ "BALL", 3, 3, 3 },
			}
			for _, dimensions in sizes do
				expect(config[dimensions[1] .. "_WIDTH"]).to.equal(dimensions[2])
				expect(config[dimensions[1] .. "_HEIGHT"]).to.equal(dimensions[3])
				expect(config[dimensions[1] .. "_LENGTH"]).to.equal(dimensions[4])
			end
		end)

		it("permite encajar todos los modelos en un carril y un tramo", function()
			expect(config.TRUCK_WIDTH).to.equal(10)
			for _, kind in { "CAR", "TRUCK", "PEDESTRIAN", "DOG", "COW", "BALL" } do
				expect(config[kind .. "_WIDTH"] <= config.LANE_WIDTH).to.equal(true)
				expect(config[kind .. "_LENGTH"] < config.SEGMENT_LENGTH).to.equal(true)
			end
			-- Lo que cruza va de lado: también su largo debe caber en un carril.
			for _, kind in { "PEDESTRIAN", "DOG", "COW", "BALL" } do
				expect(config[kind .. "_LENGTH"] <= config.LANE_WIDTH).to.equal(true)
			end
			expect(config.CAR_WIDTH + 2 * config.LANE_MARGIN <= config.LANE_WIDTH).to.equal(true)
			expect((config.LANE_WIDTH - config.TRUCK_WIDTH) / 2).to.equal(1)
			expect(config.ROAD_WIDTH).to.equal(config.LANE_COUNT * config.LANE_WIDTH)
		end)

		it("mantiene hitboxes positivas tras quitar medio stud por cada lado", function()
			expect(config.HITBOX_INSET).to.equal(0.5)
			for _, kind in { "CAR", "TRUCK", "PEDESTRIAN", "DOG", "COW", "BALL" } do
				for _, axis in { "WIDTH", "HEIGHT", "LENGTH" } do
					expect(config[kind .. "_" .. axis] - 2 * config.HITBOX_INSET > 0).to.equal(true)
				end
			end
		end)

		it("define casi-choque y obstaculos inicialmente estaticos", function()
			expect(config.NEAR_MISS_DISTANCE).to.equal(6)
			expect(config.OBSTACLES_STATIC).to.equal(true)
		end)

		it("solo habilita casi-choque para los Kind alcanzables centrados en carril contiguo", function()
			expect(type(config.NEAR_MISS_KINDS)).to.equal("table")
			local widths = { Car = config.CAR_WIDTH, Truck = config.TRUCK_WIDTH, Pedestrian = config.PEDESTRIAN_WIDTH }
			local expectedClearance = { Car = 5, Truck = 4, Pedestrian = 8 }
			local carHalfWidth = (config.CAR_WIDTH - 2 * config.HITBOX_INSET) / 2
			for kind, width in widths do
				local obstacleHalfWidth = (width - 2 * config.HITBOX_INSET) / 2
				for lane = 1, config.LANE_COUNT - 1 do
					local clearance = math.abs(config.LANE_X[lane] - config.LANE_X[lane + 1])
						- carHalfWidth
						- obstacleHalfWidth
					expect(clearance).to.equal(expectedClearance[kind])
					expect(config.NEAR_MISS_KINDS[kind]).to.equal(clearance < config.NEAR_MISS_DISTANCE)
				end
			end
			expect(table.isfrozen(config.NEAR_MISS_KINDS)).to.equal(true)
		end)

		it("nada de lo que cruza da premio por pasar cerca, quede a la distancia que quede", function()
			for _, kind in { "Pedestrian", "Dog", "Cow", "Ball" } do
				expect(config.NEAR_MISS_KINDS[kind]).to.equal(false)
			end
		end)

		it("mantiene una ventana de carretera coherente", function()
			expect(config.SEGMENT_LENGTH).to.equal(120)
			expect(config.SPAWN_AHEAD > config.SEGMENT_LENGTH).to.equal(true)
			expect(config.RECYCLE_BEHIND >= config.TRUCK_LENGTH).to.equal(true)
			expect(config.WORLD_RECENTER_DISTANCE > config.SPAWN_AHEAD + config.SEGMENT_LENGTH).to.equal(true)
		end)
	end)
end
