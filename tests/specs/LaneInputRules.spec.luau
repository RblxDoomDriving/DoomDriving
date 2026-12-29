local Config = require(script.Parent.Parent.Source.Config)
local LaneInputRules = require(script.Parent.Parent.Source.LaneInputRules)

local MIN = Config.SWIPE_MIN

-- selene: allow(undefined_variable)
return function()
	describe("LaneInputRules.fromKey", function()
		local function intent(key)
			return LaneInputRules.fromKey(key, Config.LANE_LEFT_KEYS, Config.LANE_RIGHT_KEYS)
		end

		it("A y ← piden el carril de la izquierda", function()
			expect(intent(Enum.KeyCode.A)).to.equal("Left")
			expect(intent(Enum.KeyCode.Left)).to.equal("Left")
		end)

		it("D y → piden el carril de la derecha", function()
			expect(intent(Enum.KeyCode.D)).to.equal("Right")
			expect(intent(Enum.KeyCode.Right)).to.equal("Right")
		end)

		it("W, S y las teclas del móvil no piden nada", function()
			for _, key in { Config.REEL_PREV_KEY, Config.REEL_NEXT_KEY, Config.PHONE_KEY, Config.LIKE_KEY } do
				expect(intent(key)).to.equal(nil)
			end
		end)
	end)

	describe("LaneInputRules.swipes", function()
		-- Un dedo que empieza en (500, 300) y se mueve a cada punto; devuelve lo que pide en cada paso.
		local function drag(onPhone, points)
			local swipes = LaneInputRules.swipes(MIN)
			local got = {}
			swipes.began("dedo", 500, 300, onPhone)
			for i, point in points do
				got[i] = swipes.moved("dedo", 500 + point[1], 300 + point[2]) or "nada"
			end
			return table.concat(got, ",")
		end

		it("deslizar a la izquierda o a la derecha pide ese carril", function()
			expect(drag(false, { { -MIN, 0 } })).to.equal("Left")
			expect(drag(false, { { MIN, 0 } })).to.equal("Right")
		end)

		it("cuenta justo a partir de SWIPE_MIN", function()
			expect(drag(false, { { MIN - 1, 0 } })).to.equal("nada")
			expect(drag(false, { { MIN - 1, 0 }, { MIN, 0 } })).to.equal("nada,Right")
		end)

		it("un deslizamiento mueve un solo carril, por largo que sea", function()
			expect(drag(false, { { MIN, 0 }, { MIN * 5, 0 }, { -MIN * 5, 0 } })).to.equal("Right,nada,nada")
		end)

		it("un gesto más vertical que horizontal no cambia de carril", function()
			expect(drag(false, { { MIN, MIN * 2 } })).to.equal("nada")
			expect(drag(false, { { -MIN, -MIN } })).to.equal("nada")
		end)

		it("un gesto que empieza sobre el móvil nunca cambia de carril, aunque salga de él", function()
			expect(drag(true, { { MIN, 0 }, { MIN * 10, 0 } })).to.equal("nada,nada")
		end)

		it("cada dedo cuenta por separado: uno en el móvil no bloquea al otro", function()
			local swipes = LaneInputRules.swipes(MIN)
			swipes.began("pulgar", 100, 500, true)
			swipes.began("indice", 900, 500, false)
			expect(swipes.moved("pulgar", 100 + MIN, 500)).to.equal(nil)
			expect(swipes.moved("indice", 900 - MIN, 500)).to.equal("Left")
		end)

		it("al levantar el dedo se olvida el gesto", function()
			local swipes = LaneInputRules.swipes(MIN)
			swipes.began("dedo", 500, 300, false)
			swipes.ended("dedo")
			expect(swipes.moved("dedo", 500 + MIN, 300)).to.equal(nil)
			swipes.began("dedo", 700, 300, false)
			expect(swipes.moved("dedo", 700 - MIN, 300)).to.equal("Left")
		end)
	end)
end
