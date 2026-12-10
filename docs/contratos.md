# Contratos entre épicas

Acuerdos que comparten Conducción en primera persona, Carretera infinita, Obstáculos y
tráfico, y Móvil y contenido. Los valores viven en `src/shared/Config.luau`: aquí se
explica qué significan. Si cambias uno, cámbialo en `Config` y en este documento a la vez;
`tests/integration.luau` comprueba que las medidas sigan siendo coherentes.

## Carriles y medidas

La carretera está centrada en X = 0, su superficie está en Y = 0,2 y el coche avanza
hacia **+Z**.

```text
                +Z (avance)
                    ↑
   X = +18     +6      -6     -18
       │   1   │   2   │   3   │      ← número de carril
       │  +12  │   0   │  -12  │      ← centro del carril (X)
   izquierda del conductor   derecha
```

| Medida | Valor | En `Config` |
|---|---|---|
| Carriles | 3 | `LANE_COUNT` |
| Ancho de carril | 12 studs (≈ 3,4 m) | `LANE_WIDTH` |
| Centro de cada carril | X = 12, 0, −12 | `LANE_X[carril]` |
| Carril de salida | 2 (central) | `LANE_START` |
| Ancho de la calzada | 36 studs, sin arcén | `ROAD_WIDTH` |
| Altura de la superficie | Y = 0,2 | `ROAD_Y` |
| Ancho máximo de un coche | 8 studs, ruedas incluidas | `CAR_WIDTH` |
| Hueco a cada lado del coche | 2 studs como mínimo | `LANE_MARGIN` |

- **El carril 1 es el de la izquierda del conductor.** En Roblox, mirando hacia +Z la
  izquierda es **+X**, así que el carril 1 está en X = +12 y el 3 en X = −12. Usa siempre
  `Config.LANE_X[carril]` en vez de calcular el signo a mano.
- El atributo `Lane` de los obstáculos (contrato de tramos y obstáculos) usa esta misma
  numeración, de 1 a 3.
- Escala: 1 stud ≈ 0,28 m.
- El coche provisional (`src/server/Vehicles.luau`) se construye a partir de `CAR_WIDTH`
  y mide 8 × 4,75 × 14 studs. Cualquier modelo que lo sustituya debe respetar ese ancho.
- La pista provisional (`src/server/Track.luau`) usa `ROAD_WIDTH`, `ROAD_Y` y `LANE_X`.

## Controles

| Acción | PC | Táctil | En `Config` |
|---|---|---|---|
| Cambiar al carril de la izquierda | A o ← | Deslizar a la izquierda fuera del móvil | `LANE_LEFT_KEYS` |
| Cambiar al carril de la derecha | D o → | Deslizar a la derecha fuera del móvil | `LANE_RIGHT_KEYS` |
| Subir o bajar el móvil | F | Botón 📱 | `PHONE_KEY` |
| Reel siguiente | Rueda hacia abajo o S | Deslizar hacia arriba sobre el móvil | `REEL_NEXT_KEY` |
| Reel anterior | Rueda hacia arriba o W | Deslizar hacia abajo sobre el móvil | `REEL_PREV_KEY` |
| Dar like | E | Tocar el corazón | `LIKE_KEY` |

- Cada pulsación o deslizamiento mueve un carril. En los carriles 1 y 3 no hay más
  carriles hacia fuera: el gesto no hace nada.
- Un deslizamiento cuenta a partir de `SWIPE_MIN` píxeles (40).
- Un gesto que empieza sobre el móvil nunca cambia de carril.
- La rueda, W/S, E y los deslizamientos sobre el móvil solo responden con el móvil subido.

### Qué hay hoy y qué falta

| Control | Estado | Lo implementa |
|---|---|---|
| F, rueda, E, deslizar sobre el móvil, corazón | Funciona (`src/client/Phone.luau`) | — |
| A/D y flechas para cambiar de carril | Pendiente: hoy A/D giran el coche libremente (`src/client/Drive.luau`) | Conducción en primera persona |
| Deslizar a los lados para cambiar de carril | Pendiente | Conducción en primera persona |
| W/S para pasar reels | Pendiente: hoy W/S aceleran y frenan, y quedan libres cuando el avance sea automático | Móvil y contenido |

Con mando, hoy Y sube el móvil y X da like. El mando no forma parte de este contrato.
