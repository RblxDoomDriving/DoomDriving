local Source = script.Parent.Parent.Source

local SETTINGS = {
	sizes = { Car = Vector3.new(8, 5, 14), Truck = Vector3.new(10, 10, 30), Pedestrian = Vector3.new(2, 5, 2) },
	laneX = { 12, 0, -12 },
	laneWidth = 12,
	roadY = 0.2,
	recycleBehind = 60,
	crossing = { warning = 1, speeds = { Pedestrian = 12 } },
}

-- Un mundo vacío y un campo de obstáculos sobre él. Con `world` se comparte el mundo de otro campo.
local function newField(world)
	local folder = world or Instance.new("Folder")
	local field = require(Source.ObstacleField).new(function()
		return folder
	end, SETTINGS)
	return field, folder
end

local function containers(world)
	local found = {}
	for _, child in world:GetChildren() do
		if child.Name == "Obstacles" then
			table.insert(found, child)
		end
	end
	return found
end

-- selene: allow(undefined_variable)
return function()
	describe("ObstacleField", function()
		it("crea la carpeta Obstacles una sola vez aunque se llame a init varias veces", function()
			local field, world = newField()
			field.init()
			field.init()
			expect(#containers(world)).to.equal(1)
			field.spawn("Car", 2, 100, "tramo")
			expect(#containers(world)[1]:GetChildren()).to.equal(1)
		end)

		it("reutiliza la carpeta Obstacles que ya exista en el mundo", function()
			local world = Instance.new("Folder")
			local existing = Instance.new("Folder")
			existing.Name = "Obstacles"
			existing.Parent = world
			local field = newField(world)
			field.init()
			field.spawn("Truck", 1, 100, "tramo")
			expect(#containers(world)).to.equal(1)
			expect(#existing:GetChildren()).to.equal(1)
		end)

		it("no repite ObstacleId entre dos campos del mismo mundo ni tras destroy", function()
			local first, world = newField()
			local second = newField(world)
			local seen = {}
			local function spawnSome(field)
				field.init()
				for i = 1, 5 do
					local id = field.spawn("Car", i % 3 + 1, i * 50, "tramo"):GetAttribute("ObstacleId")
					expect(type(id) == "string" and id ~= "" and not seen[id]).to.equal(true)
					seen[id] = true
				end
			end
			spawnSome(first)
			spawnSome(second)
			first.destroy()
			second.destroy()
			spawnSome(first)
			expect(#containers(world)).to.equal(1)
		end)

		it("destroy lo quita todo, se puede repetir y permite volver a empezar", function()
			local field, world = newField()
			field.init()
			field.spawn("Car", 2, 100, "tramo")
			field.destroy()
			field.destroy()
			expect(#containers(world)).to.equal(0)
			field.init()
			field.spawn("Car", 2, 100, "tramo")
			expect(#containers(world)[1]:GetChildren()).to.equal(1)
		end)

		it("destroy quita también lo que dejó otro campo en el mismo mundo", function()
			local first, world = newField()
			local second = newField(world)
			first.init()
			first.spawn("Car", 2, 100, "tramo")
			second.destroy()
			expect(#containers(world)).to.equal(0)
			second.init()
			second.spawn("Car", 2, 100, "tramo")
			expect(#containers(world)).to.equal(1)
			expect(#containers(world)[1]:GetChildren()).to.equal(1)
		end)

		it("hace cruzar con cross y step, sin repetir ObstacleId con los que están quietos", function()
			local field, world = newField()
			field.init()
			local car = field.spawn("Car", 2, 100, "tramo")
			local pedestrian = field.cross("Pedestrian", 0, 4, 200, "tramo")
			expect(pedestrian.Parent).to.equal(containers(world)[1])
			expect(pedestrian:GetAttribute("ObstacleId") ~= car:GetAttribute("ObstacleId")).to.equal(true)
			field.step(1 + 2)
			expect(pedestrian.CFrame.Position.X).to.be.near(0, 1e-3)
			expect(pedestrian:GetAttribute("Lane")).to.equal(2)
		end)

		it("spawn, cross, step y update fallan si falta init", function()
			local field = newField()
			expect(function()
				field.cross("Pedestrian", 0, 4, 100, "tramo")
			end).to.throw("Falta llamar a Obstacles.init()")
			expect(function()
				field.step(1)
			end).to.throw("Falta llamar a Obstacles.init()")
			expect(function()
				field.spawn("Car", 2, 100, "tramo")
			end).to.throw()
			expect(function()
				field.update(0)
			end).to.throw()
			field.init()
			field.destroy()
			expect(function()
				field.spawn("Car", 2, 100, "tramo")
			end).to.throw()
		end)

		it("recicla con update los que quedaron atrás", function()
			local field, world = newField()
			field.init()
			field.spawn("Car", 2, 100, "tramo")
			field.update(1000)
			expect(#containers(world)[1]:GetChildren()).to.equal(0)
		end)
	end)
end
