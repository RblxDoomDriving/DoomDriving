--!strict
-- Reglas puras del móvil (sin servicios ni tipos del motor): se prueban con TestEZ (tests/specs/PhoneRules.spec).
local UIIcons = require(script.Parent.UIIcons)

export type LikeView = { image: string, color: { number }, count: number }

local PhoneRules = {}

PhoneRules.LOWERED_FPS = 15 -- bajado, el móvil asoma pequeño: basta animarlo a 15 fps
PhoneRules.UNLIKED_RGB = table.freeze({ 255, 255, 255 })
PhoneRules.LIKED_RGB = table.freeze({ 254, 44, 85 })

-- Qué enseña el corazón: icono, color (RGB 0-255) y contador. shortcut: el like solo cuenta en el cliente.
function PhoneRules.likeView(liked: boolean, likes: number): LikeView
	return {
		image = if liked then UIIcons.HeartFilled else UIIcons.Heart,
		color = if liked then PhoneRules.LIKED_RGB else PhoneRules.UNLIKED_RGB,
		count = likes + (if liked then 1 else 0),
	}
end

-- Subido se anima cada frame; bajado, solo cuando llega nextStep.
function PhoneRules.shouldStep(raised: boolean, now: number, nextStep: number): boolean
	return raised or now >= nextStep
end

function PhoneRules.nextStep(now: number): number
	return now + 1 / PhoneRules.LOWERED_FPS
end

-- Índice del clip tras deslizar (direction: 1 siguiente, -1 anterior); el feed da la vuelta.
function PhoneRules.wrap(current: number, direction: number, count: number): number
	return (current - 1 + direction) % count + 1
end

return PhoneRules
