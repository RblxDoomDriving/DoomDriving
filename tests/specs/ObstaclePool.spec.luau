local ObstaclePool = require(script.Parent.Parent.Source.ObstaclePool)

local SIZES = {
	Car = Vector3.new(8, 5, 14),
	Truck = Vector3.new(10, 10, 30),
	Pedestrian = Vector3.new(2, 5, 2),
	Dog = Vector3.new(2, 3, 4),
	Cow = Vector3.new(4, 5, 8),
	Ball = Vector3.new(3, 3, 3),
}
local CROSSING = { warning = 1.5, speeds = { Pedestrian = 12, Dog = 20, Cow = 6, Ball = 24 } }
local LEFT, RIGHT = 0, 4 -- bordes de la calzada: X = 24 y X = -24
local BOUNCE = 1 -- studs que puede subir el modelo al dar saltitos; la caja de choque no se mueve
local LANE_X = { 12, 0, -12 }
local LANE_WIDTH = 12
local ROAD_Y = 0.2
local RECYCLE_BEHIND = 60
local EPSILON = 1e-3
local SEGMENT = "tramo-1"

local function newPool(sizes)
	local parent = Instance.new("Folder")
	local pool = ObstaclePool.new({
		sizes = sizes or SIZES,
		laneX = LANE_X,
		laneWidth = LANE_WIDTH,
		roadY = ROAD_Y,
		recycleBehind = RECYCLE_BEHIND,
		crossing = CROSSING,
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

-- Piezas del aviso (el «!» que sale encima antes de cruzar).
local function warningsOf(obstacle)
	local found = {}
	for _, part in partsOf(obstacle) do
		if part.Name == "Warning" then
			table.insert(found, part)
		end
	end
	return found
end

-- Hacia dónde mira en X: 1 hacia la izquierda del conductor (+X), -1 hacia la derecha, 0 en el sentido de la marcha.
local function facingX(obstacle)
	return math.round(obstacle.CFrame:VectorToWorldSpace(Vector3.new(0, 0, 1)).X)
end

-- selene: allow(undefined_variable)
return function()
	describe("ObstaclePool.spawn", function()
		for kind, size in SIZES do
			it(`{kind}: lleva la etiqueta Obstacle y los atributos Kind y Lane`, function()
				local pool = newPool()
				for lane = 1, 3 do
					local obstacle = pool.spawn(kind, lane, 100, SEGMENT)
					expect(obstacle:HasTag("Obstacle")).to.equal(true)
					expect(obstacle:GetAttribute("Kind")).to.equal(kind)
					expect(obstacle:GetAttribute("Lane")).to.equal(lane)
				end
			end)

			it(`{kind}: mide lo acordado y se apoya en la carretera`, function()
				local pool, parent = newPool()
				local obstacle = pool.spawn(kind, 2, 100, SEGMENT)
				expect(obstacle.Size).to.equal(size)
				expect(obstacle.CFrame.Position.Y - size.Y / 2).to.be.near(ROAD_Y, EPSILON)
				expect(obstacle.CFrame.Position.Z).to.be.near(100, EPSILON)
				expect(obstacle.Parent).to.equal(parent)
			end)

			it(`{kind}: ninguna pieza se sale de su carril`, function()
				local pool = newPool()
				for lane = 1, 3 do
					for _, part in partsOf(pool.spawn(kind, lane, 100, SEGMENT)) do
						expect(laneOverflow(part, lane) <= EPSILON).to.equal(true)
					end
				end
			end)

			it(`{kind}: el modelo tiene piezas y todas caben en la caja de choque`, function()
				local pool = newPool()
				local obstacle = pool.spawn(kind, 1, 100, SEGMENT)
				local parts = partsOf(obstacle)
				expect(#parts > 1).to.equal(true)
				for _, part in parts do
					expect(overflow(part, obstacle.CFrame.Position, size) <= EPSILON).to.equal(true)
				end
			end)

			it(`{kind}: está quieto y solo choca la caja`, function()
				local pool = newPool()
				local obstacle = pool.spawn(kind, 1, 100, SEGMENT)
				for _, part in partsOf(obstacle) do
					expect(part.Anchored).to.equal(true)
					expect(part.CanCollide).to.equal(part == obstacle)
				end
			end)
		end

		it("guarda el tramo al que pertenece", function()
			local pool = newPool()
			expect(pool.spawn("Car", 1, 100, "tramo-7"):GetAttribute("SegmentId")).to.equal("tramo-7")
		end)

		it("exige un tramo con nombre", function()
			local pool, parent = newPool()
			for _, bad in { "", 3, false } do
				expect(function()
					pool.spawn("Car", 1, 100, bad)
				end).to.throw()
			end
			expect(function()
				pool.spawn("Car", 1, 100)
			end).to.throw()
			expect(#parent:GetChildren()).to.equal(0)
		end)

		it("numera los ObstacleId con el contador que recibe", function()
			local parent = Instance.new("Folder")
			local count = 40
			local pool = ObstaclePool.new({
				sizes = SIZES,
				laneX = LANE_X,
				laneWidth = LANE_WIDTH,
				roadY = ROAD_Y,
				recycleBehind = RECYCLE_BEHIND,
				crossing = CROSSING,
				parent = parent,
				nextId = function()
					count += 1
					return count
				end,
			})
			expect(pool.spawn("Car", 1, 100, SEGMENT):GetAttribute("ObstacleId")).to.equal("obstacle-41")
			expect(pool.spawn("Car", 1, 200, SEGMENT):GetAttribute("ObstacleId")).to.equal("obstacle-42")
		end)

		it("da un ObstacleId distinto a cada uno, también entre pools", function()
			local seen = {}
			for _ = 1, 2 do
				local pool = newPool()
				for i = 1, 20 do
					local id = pool.spawn(if i % 2 == 0 then "Car" else "Truck", i % 3 + 1, i * 50, SEGMENT)
						:GetAttribute("ObstacleId")
					expect(type(id)).to.equal("string")
					expect(id ~= "" and not seen[id]).to.equal(true)
					seen[id] = true
				end
			end
		end)

		it("rechaza tipos y carriles que no existen sin crear nada", function()
			local pool, parent = newPool()
			for _, bad in { { "Tank", 1 }, { "Car", 0 }, { "Car", 4 }, { "Car", 1.5 } } do
				expect(function()
					pool.spawn(bad[1], bad[2], 100, SEGMENT)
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
			local obstacle = pool.spawn("Truck", 1, 100, SEGMENT)
			local limit = 100 + SIZES.Truck.Z / 2 + RECYCLE_BEHIND
			pool.update(limit)
			expect(obstacle.Parent).to.equal(parent)
			pool.update(limit + 1)
			expect(obstacle.Parent).to.equal(nil)
		end)

		it("solo recicla los que quedaron atrás", function()
			local pool, parent = newPool()
			pool.spawn("Car", 1, 0, SEGMENT)
			pool.spawn("Car", 2, 10, SEGMENT)
			local ahead = pool.spawn("Car", 3, 500, SEGMENT)
			pool.update(200)
			expect(#parent:GetChildren()).to.equal(1)
			expect(ahead.Parent).to.equal(parent)
		end)

		it("reutiliza el obstáculo reciclado en otro carril, con todas sus piezas", function()
			local pool, parent = newPool()
			local old = pool.spawn("Car", 1, 0, SEGMENT)
			local pieces = #partsOf(old)
			pool.update(200)
			local new = pool.spawn("Car", 3, 600, SEGMENT)
			expect(new == old).to.equal(true)
			expect(new.Parent).to.equal(parent)
			expect(new:GetAttribute("Lane")).to.equal(3)
			expect(#partsOf(new)).to.equal(pieces)
			for _, part in partsOf(new) do
				expect(laneOverflow(part, 3) <= EPSILON).to.equal(true)
				expect(overflow(part, Vector3.new(-12, ROAD_Y + 2.5, 600), SIZES.Car) <= EPSILON).to.equal(true)
			end
		end)

		it("al reciclarlo le quita la etiqueta y las referencias, y al reutilizarlo cambia de identidad", function()
			local pool = newPool()
			local obstacle = pool.spawn("Car", 1, 0, "tramo-1")
			local oldId = obstacle:GetAttribute("ObstacleId")
			pool.update(200)
			expect(obstacle:HasTag("Obstacle")).to.equal(false)
			for _, name in { "ObstacleId", "SegmentId", "Lane" } do
				expect(obstacle:GetAttribute(name)).to.equal(nil)
			end
			local new = pool.spawn("Car", 2, 600, "tramo-5")
			expect(new).to.equal(obstacle)
			expect(new:HasTag("Obstacle")).to.equal(true)
			expect(new:GetAttribute("SegmentId")).to.equal("tramo-5")
			expect(new:GetAttribute("ObstacleId") ~= oldId).to.equal(true)
		end)

		it("no convierte un coche reciclado en camión", function()
			local pool = newPool()
			local car = pool.spawn("Car", 1, 0, SEGMENT)
			pool.update(200)
			local truck = pool.spawn("Truck", 1, 600, SEGMENT)
			expect(truck == car).to.equal(false)
			expect(truck:GetAttribute("Kind")).to.equal("Truck")
		end)

		it("un obstáculo en uso no se entrega dos veces", function()
			local pool = newPool()
			pool.spawn("Car", 1, 0, SEGMENT)
			pool.update(200)
			pool.update(300)
			expect(pool.spawn("Car", 1, 600, SEGMENT) == pool.spawn("Car", 2, 600, SEGMENT)).to.equal(false)
		end)

		it("sigue funcionando si el mundo se desplaza hacia el origen", function()
			local pool, parent = newPool()
			local obstacle = pool.spawn("Car", 1, 20100, SEGMENT)
			for _, part in partsOf(obstacle) do
				part.CFrame = part.CFrame - Vector3.new(0, 0, 20000)
			end
			pool.update(50)
			expect(obstacle.Parent).to.equal(parent)
			pool.update(200)
			expect(obstacle.Parent).to.equal(nil)
		end)
	end)

	describe("ObstaclePool.cross", function()
		for kind, speed in CROSSING.speeds do
			it(`{kind}: cruza de un borde al otro y Lane dice en cada momento qué carril ocupa`, function()
				local pool = newPool()
				local obstacle = pool.cross(kind, LEFT, RIGHT, 100, SEGMENT)
				pool.step(CROSSING.warning)
				local lanes, elapsed = {}, 0
				while elapsed < 48 / speed + 0.5 do
					local x = obstacle.CFrame.Position.X
					local lane = if x >= 6 then 1 elseif x >= -6 then 2 else 3
					expect(x).to.be.near(math.max(24 - speed * elapsed, -24), EPSILON)
					expect(obstacle:GetAttribute("Lane")).to.equal(lane)
					if lanes[#lanes] ~= lane then
						table.insert(lanes, lane)
					end
					-- 1/64 y no 1/60: suma exacta, para comparar justo en la raya entre carriles
					pool.step(1 / 64)
					elapsed += 1 / 64
				end
				expect(table.concat(lanes, ",")).to.equal("1,2,3")
			end)
		end

		it("es un obstáculo como los demás: etiqueta, atributos y caja de su tamaño", function()
			local pool, parent = newPool()
			local obstacle = pool.cross("Pedestrian", LEFT, RIGHT, 100, "tramo-7")
			expect(obstacle:HasTag("Obstacle")).to.equal(true)
			expect(obstacle:GetAttribute("Kind")).to.equal("Pedestrian")
			expect(obstacle:GetAttribute("Lane")).to.equal(1)
			expect(obstacle:GetAttribute("SegmentId")).to.equal("tramo-7")
			expect(obstacle:GetAttribute("ObstacleId") ~= nil).to.equal(true)
			expect(obstacle.Size).to.equal(SIZES.Pedestrian)
			expect(obstacle.Parent).to.equal(parent)
			for _, child in obstacle:GetDescendants() do
				expect(child:HasTag("Obstacle")).to.equal(false)
			end
		end)

		it("espera fuera de la calzada y mira hacia donde va a cruzar", function()
			local pool = newPool()
			for kind, size in { Pedestrian = SIZES.Pedestrian, Cow = SIZES.Cow } do
				local right = pool.cross(kind, LEFT, RIGHT, 100, SEGMENT)
				expect(facingX(right)).to.equal(-1)
				expect(right.CFrame.Position.X - size.Z / 2 > 18).to.equal(true) -- de lado, su largo va en X
				local left = pool.cross(kind, RIGHT, LEFT, 200, SEGMENT)
				expect(facingX(left)).to.equal(1)
				expect(left.CFrame.Position.X + size.Z / 2 < -18).to.equal(true)
			end
		end)

		it("avisa antes de salir y quita el aviso al echar a andar", function()
			local pool = newPool()
			local obstacle = pool.cross("Dog", LEFT, RIGHT, 100, SEGMENT)
			local top = obstacle.CFrame.Position.Y + SIZES.Dog.Y / 2
			pool.step(CROSSING.warning - 0.1)
			expect(#warningsOf(obstacle) > 0).to.equal(true)
			for _, part in warningsOf(obstacle) do
				expect(part.CFrame.Position.Y - part.Size.Y / 2 > top).to.equal(true)
				expect(part.CanCollide or part.CanTouch or part.CanQuery).to.equal(false)
				expect(part.Anchored).to.equal(true)
			end
			expect(obstacle.CFrame.Position.X).to.equal(24)
			pool.step(0.2)
			expect(#warningsOf(obstacle)).to.equal(0)
			expect(obstacle.CFrame.Position.X < 24).to.equal(true)
		end)

		it("el modelo va dando saltitos, pero sus piezas siguen a la caja y esta solo se mueve en X", function()
			local pool = newPool()
			local obstacle = pool.cross("Pedestrian", LEFT, RIGHT, 100, SEGMENT)
			local highest = 0
			for _ = 1, 50 do
				pool.step(0.1)
				expect(obstacle.CFrame.Position.Y).to.be.near(ROAD_Y + SIZES.Pedestrian.Y / 2, EPSILON)
				expect(obstacle.CFrame.Position.Z).to.be.near(100, EPSILON)
				for _, part in partsOf(obstacle) do
					local at = obstacle.CFrame:ToObjectSpace(part.CFrame).Position
					local room = (SIZES.Pedestrian - part.Size) / 2
					expect(math.abs(at.X) <= room.X + EPSILON).to.equal(true)
					expect(math.abs(at.Z) <= room.Z + EPSILON).to.equal(true)
					if part.Name ~= "Warning" then
						expect(at.Y >= -room.Y - EPSILON and at.Y <= room.Y + BOUNCE).to.equal(true)
						highest = math.max(highest, at.Y - room.Y)
					end
				end
			end
			expect(highest > 0.1).to.equal(true)
		end)

		it("al llegar se queda en el otro borde, apoyado en el suelo, hasta que se recicla", function()
			local pool, parent = newPool()
			local obstacle = pool.cross("Cow", LEFT, RIGHT, 100, SEGMENT)
			pool.step(60)
			pool.step(60)
			expect(obstacle.CFrame.Position.X).to.be.near(-24, EPSILON)
			for _, part in partsOf(obstacle) do
				local at = obstacle.CFrame:ToObjectSpace(part.CFrame).Position
				expect(math.abs(at.Y) + part.Size.Y / 2 <= SIZES.Cow.Y / 2 + EPSILON).to.equal(true)
			end
			-- De lado, lo que ocupa en Z es su ancho (4), no su largo (8).
			local limit = 100 + SIZES.Cow.X / 2 + RECYCLE_BEHIND
			pool.update(limit - 0.1)
			expect(obstacle.Parent).to.equal(parent)
			pool.update(limit + 0.1)
			expect(obstacle.Parent).to.equal(nil)
		end)

		it("sigue cruzando en su sitio si el mundo se desplaza hacia el origen", function()
			local pool = newPool()
			local obstacle = pool.cross("Pedestrian", LEFT, RIGHT, 20100, SEGMENT)
			pool.step(CROSSING.warning + 1)
			for _, part in partsOf(obstacle) do
				part.CFrame = part.CFrame - Vector3.new(0, 0, 20000)
			end
			pool.step(1)
			expect(obstacle.CFrame.Position.X).to.be.near(0, EPSILON)
			for _, part in partsOf(obstacle) do
				expect(math.abs(part.CFrame.Position.Z - 100) <= SIZES.Pedestrian.X).to.equal(true)
			end
		end)

		it("reciclado a mitad del aviso, vuelve quieto, de frente y sin aviso", function()
			local pool = newPool()
			local old = pool.cross("Pedestrian", LEFT, RIGHT, 0, SEGMENT)
			pool.update(200)
			local new = pool.spawn("Pedestrian", 3, 600, SEGMENT)
			expect(new).to.equal(old)
			expect(#warningsOf(new)).to.equal(0)
			expect(facingX(new)).to.equal(0)
			pool.step(10)
			expect((new.CFrame.Position - Vector3.new(-12, ROAD_Y + 2.5, 600)).Magnitude).to.be.near(0, EPSILON)
			expect(new:GetAttribute("Lane")).to.equal(3)
		end)

		it("reciclado y vuelto a cruzar, empieza el cruce de cero", function()
			local pool = newPool()
			local old = pool.cross("Dog", LEFT, RIGHT, 0, SEGMENT)
			local oldId = old:GetAttribute("ObstacleId")
			pool.step(60)
			pool.update(200)
			local new = pool.cross("Dog", RIGHT, LEFT, 600, SEGMENT)
			expect(new).to.equal(old)
			expect(new:GetAttribute("ObstacleId") ~= oldId).to.equal(true)
			expect(new:GetAttribute("Lane")).to.equal(3)
			expect(new.CFrame.Position.X).to.equal(-24)
			expect(#warningsOf(new) > 0).to.equal(true)
		end)

		it("step no mueve a los que están quietos", function()
			local pool = newPool()
			local car = pool.spawn("Car", 1, 100, SEGMENT)
			local before = car.CFrame
			pool.step(5)
			expect(car.CFrame).to.equal(before)
		end)

		it("rechaza sin crear nada lo que no cruza, los carriles que no existen y un cruce a ninguna parte", function()
			local pool, parent = newPool()
			for _, bad in
				{
					{ "Car", LEFT, RIGHT },
					{ "Tank", LEFT, RIGHT },
					{ "Dog", -1, RIGHT },
					{ "Dog", LEFT, 5 },
					{ "Dog", 1.5, RIGHT },
					{ "Dog", 2, 2 },
				}
			do
				expect(function()
					pool.cross(bad[1], bad[2], bad[3], 100, SEGMENT)
				end).to.throw()
			end
			expect(function()
				pool.cross("Dog", LEFT, RIGHT, 100, "")
			end).to.throw()
			expect(#parent:GetChildren()).to.equal(0)
		end)
	end)

	describe("ObstaclePool.destroy", function()
		it("quita todos los obstáculos y se puede repetir", function()
			local pool, parent = newPool()
			pool.spawn("Car", 1, 0, SEGMENT)
			pool.spawn("Truck", 2, 500, SEGMENT)
			pool.update(200)
			pool.destroy()
			pool.destroy()
			expect(#parent:GetChildren()).to.equal(0)
		end)
	end)
end
