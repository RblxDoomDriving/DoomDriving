--!strict
-- Especificación compartida, no un bus de eventos ni validadores ejecutables.
-- ServerValidated declara una obligación FUTURA: no acredita validación implementada.
-- Semántica, unidades y reglas completas: docs/contratos.md.
export type Lane = number -- entero 1..Config.LANE_COUNT
export type ObstacleKind = "Car" | "Truck" | "Pedestrian" | "Dog" | "Cow" | "Ball"
export type RunEndReason = "Collision" | "Quit"
export type RunContext = {
	runId: string,
	sequence: number, -- creciente por emisor y run; deduplicación
}
export type RunStarted = RunContext & {
	distance: number,
	speed: number,
	lane: Lane,
}
export type RunEnded = RunContext & {
	distance: number,
	reason: RunEndReason,
}
export type Collision = RunContext & {
	obstacleId: string,
	lane: Lane,
	distance: number,
}
export type NearMiss = RunContext & {
	obstacleId: string,
	lane: Lane, -- carril del obstáculo, no del coche
	distance: number,
	clearance: number,
}
export type PhoneRaised = RunContext
export type PhoneLowered = RunContext
export type VideoWatched = RunContext & {
	videoId: string,
	watchedSeconds: number,
}
export type VideoLiked = RunContext & {
	videoId: string,
	liked: boolean, -- estado deseado, no toggle
}
export type Segment = {
	segmentId: string, -- nueva identidad por cada uso de una pieza del pool
	startDistance: number, -- inicio lógico, no Z local; intervalo [inicio, inicio + largo)
	length: number,
}
export type Obstacle = {
	ObstacleId: string, -- mismos nombres que los atributos de la raíz; no los del payload
	SegmentId: string,
	Kind: ObstacleKind,
	Lane: Lane,
}
export type EventDescriptor = {
	Emitter: "server" | "client",
	Receiver: "client" | "server",
	Fields: { string },
	ServerValidated: boolean,
	ServerChecks: { string },
}

local function event(
	emitter: "server" | "client",
	receiver: "client" | "server",
	fields: { string },
	checks: { string }
): EventDescriptor
	if emitter == "client" and receiver == "server" then
		-- Obligación futura común, no un limitador implementado.
		-- TODO(seguridad): revisar exploits por ráfagas y alternancia entre los cuatro remotos
		-- antes de habilitarlos; limitar antes de mutaciones, premios o escrituras.
		table.insert(checks, 1, "rate limiting por jugador")
	end
	return table.freeze({
		Emitter = emitter,
		Receiver = receiver,
		Fields = table.freeze(fields),
		ServerValidated = true,
		ServerChecks = table.freeze(checks),
	})
end

return table.freeze({
	Events = table.freeze({
		RunStarted = event("server", "client", {
			"runId:string",
			"sequence:integer",
			"distance:number",
			"speed:number",
			"lane:Lane",
		}, { "sin partida activa", "distance=0", "speed=Config.INITIAL_SPEED", "lane=Config.LANE_START" }),
		RunEnded = event("server", "client", {
			"runId:string",
			"sequence:integer",
			"distance:number",
			"reason:Collision|Quit",
		}, { "partida activa", "distancia autoritativa", "motivo permitido", "una sola finalizacion" }),
		Collision = event("server", "client", {
			"runId:string",
			"sequence:integer",
			"obstacleId:string",
			"lane:Lane",
			"distance:number",
		}, { "partida activa", "obstaculo vivo de la partida", "contacto de hitboxes", "una vez por obstaculo" }),
		NearMiss = event("server", "client", {
			"runId:string",
			"sequence:integer",
			"obstacleId:string",
			"lane:Lane",
			"distance:number",
			"clearance:number",
		}, {
			"partida activa",
			"obstaculo vivo",
			"Config.NEAR_MISS_KINDS[Kind]=true",
			"carril mas cercano en X; empate menor indice",
			"carril contiguo al pasar",
			"sin colision",
			"clearance<Config.NEAR_MISS_DISTANCE",
			"una vez por obstaculo",
		}),
		PhoneRaised = event("client", "server", {
			"runId:string",
			"sequence:integer",
		}, { "emisor autenticado", "partida propia activa", "tipos y secuencia", "transicion bajado a subido" }),
		PhoneLowered = event("client", "server", {
			"runId:string",
			"sequence:integer",
		}, { "emisor autenticado", "partida propia activa", "tipos y secuencia", "transicion subido a bajado" }),
		VideoWatched = event("client", "server", {
			"runId:string",
			"sequence:integer",
			"videoId:string",
			"watchedSeconds:number",
		}, {
			"emisor autenticado",
			"partida propia activa",
			"tipos y secuencia",
			"movil subido",
			"video del catalogo",
			"tiempo finito positivo acotado por servidor",
			"sin acreditar dos veces el mismo intervalo",
		}),
		VideoLiked = event("client", "server", {
			"runId:string",
			"sequence:integer",
			"videoId:string",
			"liked:boolean",
		}, {
			"emisor autenticado",
			"partida propia activa",
			"tipos y secuencia",
			"movil subido",
			"video del catalogo",
			"estado idempotente por jugador y video",
		}),
	}),
	Segment = table.freeze({
		Emitter = "Road",
		Receivers = table.freeze({ "Obstacles", "Match" }),
		Created = "SegmentCreated",
		Recycled = "SegmentRecycled",
		Fields = table.freeze({ "segmentId:string", "startDistance:number", "length:number" }),
	}),
	Obstacle = table.freeze({
		Tag = "Obstacle",
		Attributes = table.freeze({
			Kind = "Car|Truck|Pedestrian|Dog|Cow|Ball",
			Lane = "integer:1..Config.LANE_COUNT",
			ObstacleId = "string",
			SegmentId = "string",
		}),
	}),
})
