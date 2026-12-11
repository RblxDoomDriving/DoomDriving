# Contratos entre épicas

Acuerdos que comparten Conducción en primera persona, Carretera infinita, Obstáculos y
tráfico, y Móvil y contenido. Los valores viven en `src/shared/Config.luau`: aquí se
explica qué significan. Si cambias uno, cámbialo en `Config` y en este documento a la vez;
`tests/integration.luau` comprueba que las medidas sigan siendo coherentes.

Las constantes que solo usa un lado y no son contrato (posición del móvil en pantalla, piezas
del coche provisional) están en `src/client/Constants.luau` y `src/server/Constants.luau`.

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

## Entorno de la carretera

Revisado el 10 de diciembre de 2026 abriendo en Studio el lugar que genera
`rojo build default.project.json`.

**Qué hay**

- `Workspace` solo contiene `Terrain` (vacío) y `Camera`. No hay Baseplate ni
  `SpawnLocation`: el suelo, los muros y los obstáculos los crea `Track.build()` al
  arrancar el servidor, salvo que ya exista una carpeta `Workspace.Track`.
- `Lighting` está con los valores por defecto del motor: las 14:00, sin `Sky`, sin
  `Atmosphere`, sin efectos y sin niebla útil (`FogEnd` = 100 000).
- Física por defecto: gravedad 196,2, `StreamingEnabled` desactivado y
  `FallenPartsDestroyHeight` = −500. El juego devuelve el coche al checkpoint antes,
  en `Config.FALL_Y` = −50.
- `default.project.json` no describe `Workspace` ni `Lighting`. Lo que no cree el código
  sale con los valores por defecto, y lo que se añada a mano en Team Create no queda en
  el repo.
- La cuenta de Studio con la que se hizo la revisión no tiene ningún lugar de Team
  Create compartido, así que no se ha podido revisar ningún mapa hecho a mano.

**Qué implica para la carretera**

- La carretera no puede apoyarse en un Baseplate. En el lugar construido no existe, y
  el de la plantilla de Studio mide 2048 × 2048: se acaba en Z = 1024 y la pista
  provisional ya llega a Z = 1200. Cada tramo tiene que traer su propio suelo y sus
  bordes.
- El jugador aparece en el origen. El primer tramo debe cubrir X = 0, Z = 0.
- `ROAD_Y` = 0,2 deja la calzada 0,2 studs por encima de un Baseplate normal (Y = 0),
  por si el mapa de Team Create lo incluye, para que no parpadeen las dos superficies.
- Con la vista despejada hasta el horizonte se verá aparecer y desaparecer cada tramo.
  Hace falta niebla o atmósfera, puesta por código o en `default.project.json` para que
  quede en el repo.
- Las posiciones pierden precisión al alejarse del origen: a 100 000 studs el paso
  mínimo ya es de unos 0,008 studs, y a 120 studs/s se llega ahí en 14 minutos.
  Carretera infinita tiene que recolocar el mundo cerca del origen antes de eso.

**Pendiente de decidir**

- Si va a existir un mapa de Team Create o todo el entorno se genera por código.
- La ambientación (ciudad, autopista, desierto…) y quién fija la iluminación y la
  niebla. Encaja en Arte, audio y sensación de juego.
