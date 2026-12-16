local ObstaclePool = require(script.Parent.Parent.Source.ObstaclePool)

local SIZES = { Car = Vector3.new(8, 5, 14), Truck = Vector3.new(10, 10, 30) }
local LANE_X = { 12, 0, -12 }
local LANE_WIDTH = 12
local ROAD_Y = 0.2
local RECYCLE_BEHIND = 60
local EPSILON = 1e-3

local function newPool(sizes)
	local parent = Instance.new("Folder")
	local pool = ObstaclePool.new({
		sizes = sizes or SIZES,
		laneX = LANE_X,
		laneWidth = LANE_WIDTH,
		roadY = ROAD_Y,
		recycleBehind = RECYCLE_BEHIND,
		parent = parent,
	})
	return pool, parent
end

-- El obstáculo y todas sus piezas decorativas.
local function partsOf(obstacle)
	local parts = { obstacle }
	for _, child in obstacle:GetDescendants() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	return parts
end

-- Cuánto sobresale `part` de una caja, en el eje que más (negativo o 0: está dentro).
local function overflow(part, center, size)
	local delta, half = part.CFrame.Position - center, (part.Size - size) / 2
	return math.max(math.abs(delta.X) + half.X, math.abs(delta.Y) + half.Y, math.abs(delta.Z) + half.Z)
end

local function laneOverflow(part, lane)
	return math.abs(part.CFrame.Position.X - LANE_X[lane]) + part.Size.X / 2 - LANE_WIDTH / 2
end

-- selene: allow(undefined_variable)
return function()
	describe("ObstaclePool.spawn", function()
		for kind, size in SIZES do
			it(`{kind}: lleva la etiqueta Obstacle y los atributos Kind y Lane`, function()
				local pool = newPool()
				for lane = 1, 3 do
					local obstacle = pool.spawn(kind, lane, 100)
					expect(obstacle:HasTag("Obstacle")).to.equal(true)
					expect(obstacle:GetAttribute("Kind")).to.equal(kind)
					expect(obstacle:GetAttribute("Lane")).to.equal(lane)
				end
			end)

			it(`{kind}: mide lo acordado y se apoya en la carretera`, function()
				local pool, parent = newPool()
				local obstacle = pool.spawn(kind, 2, 100)
				expect(obstacle.Size).to.equal(size)
				expect(obstacle.CFrame.Position.Y - size.Y / 2).to.be.near(ROAD_Y, EPSILON)
				expect(obstacle.CFrame.Position.Z).to.be.near(100, EPSILON)
				expect(obstacle.Parent).to.equal(parent)
			end)

			it(`{kind}: ninguna pieza se sale de su carril`, function()
				local pool = newPool()
				for lane = 1, 3 do
					for _, part in partsOf(pool.spawn(kind, lane, 100)) do
						expect(laneOverflow(part, lane) <= EPSILON).to.equal(true)
					end
				end
			end)

			it(`{kind}: el modelo tiene piezas y todas caben en la caja de choque`, function()
				local pool = newPool()
				local obstacle = pool.spawn(kind, 1, 100)
				local parts = partsOf(obstacle)
				expect(#parts > 1).to.equal(true)
				for _, part in parts do
					expect(overflow(part, obstacle.CFrame.Position, size) <= EPSILON).to.equal(true)
				end
			end)

			it(`{kind}: está quieto y solo choca la caja`, function()
				local pool = newPool()
				local obstacle = pool.spawn(kind, 1, 100)
				for _, part in partsOf(obstacle) do
					expect(part.Anchored).to.equal(true)
					expect(part.CanCollide).to.equal(part == obstacle)
				end
			end)
		end

		it("rechaza tipos y carriles que no existen sin crear nada", function()
			local pool, parent = newPool()
			for _, bad in { { "Tank", 1 }, { "Car", 0 }, { "Car", 4 }, { "Car", 1.5 } } do
				expect(function()
					pool.spawn(bad[1], bad[2], 100)
				end).to.throw()
			end
			expect(#parent:GetChildren()).to.equal(0)
		end)

		it("rechaza un tamaño que no cabe en el carril", function()
			expect(function()
				newPool({ Car = Vector3.new(LANE_WIDTH + 1, 5, 14) })
			end).to.throw()
		end)
	end)

	describe("ObstaclePool.update", function()
		it("no recicla hasta que el obstáculo entero queda atrás", function()
			local pool, parent = newPool()
			local obstacle = pool.spawn("Truck", 1, 100)
			local limit = 100 + SIZES.Truck.Z / 2 + RECYCLE_BEHIND
			pool.update(limit)
			expect(obstacle.Parent).to.equal(parent)
			pool.update(limit + 1)
			expect(obstacle.Parent).to.equal(nil)
		end)

		it("solo recicla los que quedaron atrás", function()
			local pool, parent = newPool()
			pool.spawn("Car", 1, 0)
			pool.spawn("Car", 2, 10)
			local ahead = pool.spawn("Car", 3, 500)
			pool.update(200)
			expect(#parent:GetChildren()).to.equal(1)
			expect(ahead.Parent).to.equal(parent)
		end)

		it("reutiliza el obstáculo reciclado en otro carril, con todas sus piezas", function()
			local pool, parent = newPool()
			local old = pool.spawn("Car", 1, 0)
			local pieces = #partsOf(old)
			pool.update(200)
			local new = pool.spawn("Car", 3, 600)
			expect(new == old).to.equal(true)
			expect(new.Parent).to.equal(parent)
			expect(new:GetAttribute("Lane")).to.equal(3)
			expect(#partsOf(new)).to.equal(pieces)
			for _, part in partsOf(new) do
				expect(laneOverflow(part, 3) <= EPSILON).to.equal(true)
				expect(overflow(part, Vector3.new(-12, ROAD_Y + 2.5, 600), SIZES.Car) <= EPSILON).to.equal(true)
			end
		end)

		it("no convierte un coche reciclado en camión", function()
			local pool = newPool()
			local car = pool.spawn("Car", 1, 0)
			pool.update(200)
			local truck = pool.spawn("Truck", 1, 600)
			expect(truck == car).to.equal(false)
			expect(truck:GetAttribute("Kind")).to.equal("Truck")
		end)

		it("un obstáculo en uso no se entrega dos veces", function()
			local pool = newPool()
			pool.spawn("Car", 1, 0)
			pool.update(200)
			pool.update(300)
			expect(pool.spawn("Car", 1, 600) == pool.spawn("Car", 2, 600)).to.equal(false)
		end)

		it("sigue funcionando si el mundo se desplaza hacia el origen", function()
			local pool, parent = newPool()
			local obstacle = pool.spawn("Car", 1, 20100)
			for _, part in partsOf(obstacle) do
				part.CFrame = part.CFrame - Vector3.new(0, 0, 20000)
			end
			pool.update(50)
			expect(obstacle.Parent).to.equal(parent)
			pool.update(200)
			expect(obstacle.Parent).to.equal(nil)
		end)
	end)

	describe("ObstaclePool.destroy", function()
		it("quita todos los obstáculos y se puede repetir", function()
			local pool, parent = newPool()
			pool.spawn("Car", 1, 0)
			pool.spawn("Truck", 2, 500)
			pool.update(200)
			pool.destroy()
			pool.destroy()
			expect(#parent:GetChildren()).to.equal(0)
		end)
	end)
end
