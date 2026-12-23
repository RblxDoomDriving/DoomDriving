--!strict
-- Lo que se edita para montar una prueba en la escena (tests/README.md, "Escena de prueba").
export type Obstacle = { kind: string, lane: number, z: number }

return table.freeze({
	LENGTH = 600, -- studs del tramo recto; al acabarlo, el jugador de mentira vuelve al inicio
	AHEAD = 150, -- studs por delante del jugador donde cae lo que se pone con los botones
	CROSS_AHEAD = 220, -- igual para lo que cruza: más lejos, porque primero avisa y tarda en llegar a los carriles
	KINDS = { "Car", "Truck" }, -- tipos con botón; añade aquí los que Obstacles aprenda a poner quietos
	CROSSERS = { "Pedestrian", "Dog", "Cow", "Ball" }, -- tipos con botones para cruzar de un borde al otro

	-- z: centro del obstáculo, de 0 a LENGTH. Carril 1 = izquierda del conductor.
	obstacles = {
		{ kind = "Car", lane = 1, z = 150 },
		{ kind = "Truck", lane = 3, z = 150 },
		{ kind = "Car", lane = 2, z = 300 }, -- en el carril de salida: sin tocar nada, el jugador choca aquí
		{ kind = "Truck", lane = 1, z = 450 },
		{ kind = "Car", lane = 2, z = 450 },
	} :: { Obstacle },
})
