--!nonstrict
-- Clips: lista de vídeos del feed del móvil (src/client/Phone.luau). Para añadir uno nuevo:
--   1) añade su decorado en SceneBuilder (builders[sceneName]); los gatos con CatFactory
--   2) añade su animación en SceneScripts[sceneName]
--   3) añade una entrada aquí abajo.
-- soundIds: nombre -> asset id. "music" suena en bucle mientras el clip está en pantalla con el
-- móvil subido; los demás los disparan los "cues" de SceneScripts por nombre.
-- Todos los sonidos son gratuitos de la Creator Store (ver lista SOUNDS).

local SOUNDS = {
	meow = "rbxassetid://136138461897866", -- "Cat Meow"
	pop = "rbxassetid://106984966606682", -- "Cartoon Pop - Daily Sounds"
	glass = "rbxassetid://139826391278483", -- "glass_shatter_09"
	clap = "rbxassetid://9114771792", -- "Hand Slap Claps 3 (SFX)" ProSoundEffects
	boing = "rbxassetid://2772396665", -- "Cartoon Jump Sound - BOING"
	whoosh = "rbxassetid://137081214744553", -- "whoosh"
	music_funny = "rbxassetid://1847063404", -- "Ding-a-ling" (APM Music)
	music_soft = "rbxassetid://1838650407", -- "Music Box (30s)" (APM Music)
}

local Clips = {
	{
		id = "juzga",
		title = "Gato que juzga",
		sceneName = "Juzga",
		caption = "yo viendo tus decisiones a las 3 AM \u{1F610} #gato #3am #juzgando",
		user = "michi.juez",
		duration = 8,
		likes = 128400,
		comments = 2310,
		saves = 8904,
		shares = 15200,
		musicName = "Music Box - cajita de musica",
		soundIds = { music = SOUNDS.music_soft },
		avatar = "\u{1F63E}",
	},
	{
		id = "vasito",
		title = "Vasito al borde",
		sceneName = "Vasito",
		caption = "no fue mi culpa \u{1F607} el vaso se tiro solito #gato #vaso",
		user = "naranjita.caos",
		duration = 9,
		likes = 452100,
		comments = 9870,
		saves = 30100,
		shares = 61400,
		musicName = "Ding-a-ling - sonido original",
		soundIds = { music = SOUNDS.music_funny, glass = SOUNDS.glass, whoosh = SOUNDS.whoosh, meow = SOUNDS.meow },
		avatar = "\u{1F63C}",
	},
	{
		id = "aplausos",
		title = "Gato aplaudiendo",
		sceneName = "Aplausos",
		caption = "cuando dices que vas a dormir temprano \u{1F44F}\u{1F44F}",
		user = "michi.aplausos",
		duration = 8,
		likes = 98700,
		comments = 1540,
		saves = 4200,
		shares = 22800,
		musicName = "Ding-a-ling - sonido original",
		soundIds = { music = SOUNDS.music_funny, clap = SOUNDS.clap },
		avatar = "\u{1F639}",
	},
	{
		id = "pepino",
		title = "POV: eres un pepino",
		sceneName = "Pepino",
		caption = "POV: eres un pepino (era un calcetin) \u{1F952}\u{1F9E6}",
		user = "pov.del.suelo",
		duration = 9,
		likes = 1203000,
		comments = 15300,
		saves = 88000,
		shares = 140500,
		musicName = "Ding-a-ling - sonido original",
		soundIds = { music = SOUNDS.music_funny, boing = SOUNDS.boing, whoosh = SOUNDS.whoosh, meow = SOUNDS.meow },
		avatar = "\u{1F640}",
	},
	{
		id = "gatito",
		title = "Me transformo en gatito",
		sceneName = "Gatito",
		caption = "cute little kitty \u{2728} *se agacha* *pop*",
		user = "blocky.transforma",
		duration = 9,
		likes = 760300,
		comments = 12000,
		saves = 51700,
		shares = 93400,
		musicName = "Ding-a-ling - sonido original",
		soundIds = { music = SOUNDS.music_funny, pop = SOUNDS.pop, meow = SOUNDS.meow },
		avatar = "\u{1F642}",
	},
	{
		id = "luna",
		title = "Mi luna, mi miau",
		sceneName = "Luna",
		caption = "mi luna mi miau \u{1F319}\u{1F5A4} #gatonegro #cozy",
		user = "luna.la.gata",
		duration = 9,
		likes = 312500,
		comments = 4100,
		saves = 27300,
		shares = 9800,
		musicName = "Music Box - cajita de musica",
		soundIds = { music = SOUNDS.music_soft, meow = SOUNDS.meow },
		avatar = "\u{1F408}",
	},
}

Clips.SOUNDS = SOUNDS
return Clips
