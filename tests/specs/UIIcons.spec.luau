local UIIcons = require(script.Parent.Parent.Source.UIIcons)

local KEYS = { "NavHome", "NavSearch", "NavCreate", "NavInbox", "NavProfile", "Heart", "HeartFilled", "Phone" }

-- selene: allow(undefined_variable)
return function()
	describe("UIIcons", function()
		it("define los ocho iconos que usa el móvil", function()
			for _, key in KEYS do
				expect(UIIcons[key]).to.be.a("string")
			end
		end)

		it("cada icono es una imagen publicada en Roblox (rbxassetid://número)", function()
			local count = 0
			for _, id in UIIcons do
				count += 1
				expect(string.match(id, "^rbxassetid://%d+$")).to.be.ok()
			end
			expect(count).to.equal(#KEYS)
		end)

		it("el corazón con like y sin like son imágenes distintas", function()
			expect(UIIcons.Heart).to.be.a("string")
			expect(UIIcons.Heart).never.to.equal(UIIcons.HeartFilled)
		end)

		it("no se puede modificar desde otro script", function()
			expect(table.isfrozen(UIIcons)).to.equal(true)
		end)
	end)
end
