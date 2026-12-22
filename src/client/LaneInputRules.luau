--!strict
-- Traduce teclas y deslizamientos a una intención de carril. Reglas puras, sin servicios del motor: se prueban
-- con TestEZ (tests/specs/LaneInputRules.spec). LaneInput las conecta al teclado y a la pantalla táctil.
-- Aquí no se sabe en qué carril va el coche: eso, y los bordes de la carretera, son del sistema de carriles.
export type Intent = "Left" | "Right"
export type Swipes = {
	-- touch identifica al dedo; onPhone: el gesto empieza sobre el móvil del juego.
	began: (touch: any, x: number, y: number, onPhone: boolean) -> (),
	moved: (touch: any, x: number, y: number) -> Intent?,
	ended: (touch: any) -> (),
}

local LaneInputRules = {}

-- Qué carril pide una tecla; nil si no es de carril.
function LaneInputRules.fromKey(key: Enum.KeyCode, leftKeys: { Enum.KeyCode }, rightKeys: { Enum.KeyCode }): Intent?
	if table.find(leftKeys, key) then
		return "Left"
	elseif table.find(rightKeys, key) then
		return "Right"
	end
	return nil
end

-- Sigue cada dedo por separado. Pide el carril en cuanto el dedo recorre minPixels, sin esperar a que se levante:
-- a 120 studs/s ese retraso se nota. Cada gesto pide un carril como mucho.
function LaneInputRules.swipes(minPixels: number): Swipes
	local starts: { [any]: { x: number, y: number } } = {}

	return {
		began = function(touch, x, y, onPhone)
			starts[touch] = if onPhone then nil else { x = x, y = y }
		end,

		moved = function(touch, x, y)
			local start = starts[touch]
			if not start then
				return nil
			end
			local dx, dy = x - start.x, y - start.y
			if math.abs(dx) < minPixels or math.abs(dx) <= math.abs(dy) then
				return nil
			end
			starts[touch] = nil -- gesto gastado: para otro carril hay que levantar el dedo
			return if dx < 0 then "Left" else "Right"
		end,

		ended = function(touch)
			starts[touch] = nil
		end,
	}
end

return table.freeze(LaneInputRules)
