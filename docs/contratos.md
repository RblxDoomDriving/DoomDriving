# Contratos entre épicas

Acuerdos que comparten Conducción en primera persona, Carretera infinita, Obstáculos y
tráfico, y Móvil y contenido. Los valores viven en `src/shared/Config.luau`: aquí se
explica qué significan. Si cambias uno, cámbialo en `Config` y en este documento a la vez;
`tests/integration.luau` comprueba que las medidas sigan siendo coherentes.

Los tipos y descriptores de eventos están en `src/shared/Contracts.luau`; las pruebas
de configuración y del catálogo están en `tests/specs/Config.spec.luau` y
`tests/specs/Contracts.spec.luau`. **Estos contratos no implementan sistemas**:
no crean remotos, carretera, obstáculos, movimiento, detección ni recentrado.
`ServerValidated = true` significa «el servidor deberá validarlo», no que ya exista
ese validador. Los valores iniciales se ajustarán probando en Studio.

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
| Alto y largo del coche | 5 × 14 studs | `CAR_HEIGHT`, `CAR_LENGTH` |
| Camión: ancho × alto × largo | 10 × 10 × 30 studs | `TRUCK_WIDTH`, `TRUCK_HEIGHT`, `TRUCK_LENGTH` |
| Peatón: ancho × alto × largo | 2 × 5 × 2 studs | `PEDESTRIAN_WIDTH`, `PEDESTRIAN_HEIGHT`, `PEDESTRIAN_LENGTH` |
| Perro: ancho × alto × largo | 2 × 3 × 4 studs | `DOG_WIDTH`, `DOG_HEIGHT`, `DOG_LENGTH` |
| Vaca: ancho × alto × largo | 4 × 5 × 8 studs | `COW_WIDTH`, `COW_HEIGHT`, `COW_LENGTH` |
| Pelota: ancho × alto × largo | 3 × 3 × 3 studs | `BALL_WIDTH`, `BALL_HEIGHT`, `BALL_LENGTH` |
| Reducción de hitbox por cara | 0,5 stud | `HITBOX_INSET` |
| Umbral de casi-choque | Menos de 6 studs | `NEAR_MISS_DISTANCE` |
| Tipos que pueden generar casi-choque | `Car`, `Truck`; no lo que cruza (`Pedestrian`, `Dog`, `Cow`, `Ball`) | `NEAR_MISS_KINDS` |

- **El carril 1 es el de la izquierda del conductor.** En Roblox, mirando hacia +Z la
  izquierda es **+X**, así que el carril 1 está en X = +12 y el 3 en X = −12. Usa siempre
  `Config.LANE_X[carril]` en vez de calcular el signo a mano.
- El atributo `Lane` de los obstáculos (contrato de tramos y obstáculos) usa esta misma
  numeración, de 1 a 3.
- Escala: 1 stud ≈ 0,28 m.
- El coche provisional (`src/server/Vehicles.luau`) se construye a partir de `CAR_WIDTH`
  y mide 8 × 4,75 × 14 studs. Cualquier modelo que lo sustituya debe respetar ese ancho.
- La pista provisional (`src/server/Track.luau`) usa `ROAD_WIDTH` y `ROAD_Y`; sus carros y
  camiones los coloca `Obstacles` con `LANE_X`.
- El contrato futuro del coche es 8 × 5 × 14; no se cambia el modelo provisional
  en esta tarea. El camión centrado deja 1 stud por lado en un carril de 12;
  `LANE_MARGIN` es el margen del coche, no un requisito para todos los obstáculos.

## Avance, velocidad y origen del mundo

**Decisión DOO-27:** el coche avanzará hacia +Z por código. La carretera y los
obstáculos permanecerán quietos salvo el recentrado común. El tráfico móvil es
una mejora posterior (`OBSTACLES_STATIC = true`). Peatones, animales y objetos sí
cruzan, pero solo se mueven en X: ninguno avanza en Z (ver «Lo que cruza la carretera»).

| Medida | Valor inicial | En `Config` |
|---|---|---|
| Largo de tramo | 120 studs | `SEGMENT_LENGTH` |
| Cobertura por delante | Al menos 400 studs | `SPAWN_AHEAD` |
| Reciclado por detrás | Más de 60 studs desde el final del tramo | `RECYCLE_BEHIND` |
| Velocidad inicial | 60 studs/s | `INITIAL_SPEED` |
| Velocidad máxima | 120 studs/s | `MAX_SPEED` |
| Distancia para alcanzar la máxima | 5 000 studs | `SPEED_RAMP_DISTANCE` |
| Umbral de recentrado | Z local mayor que 20 000 studs | `WORLD_RECENTER_DISTANCE` |
| Obstáculos estáticos | Sí | `OBSTACLES_STATIC` |

La progresión será continua, no por escalones:

```text
v(d) = INITIAL_SPEED + (MAX_SPEED - INITIAL_SPEED)
       * clamp(d / SPEED_RAMP_DISTANCE, 0, 1)
```

`d` es la distancia total de avance autoritativa de la partida, en studs; no la
posición local Z, ni el desplazamiento lateral, ni la longitud de un salto.
Al empezar es cero. A 1 250 / 2 500 / 3 750 / 5 000 studs corresponden
75 / 90 / 105 / 120 studs/s; después se mantiene en 120.
La da `Difficulty.at(d, Config)` (`src/shared/Difficulty.luau`), sin mover nada.

La misma función devuelve la densidad de obstáculos, de 0 (fácil) a 1 (difícil). Sube con la
misma fórmula de 0,2 (`START_DENSITY`) a 0,9 (`MAX_DENSITY`), pero durante 15 000 studs
(`DENSITY_RAMP_DISTANCE`), para que la partida siga complicándose tras la velocidad máxima.

Todo lo desplazable pertenecerá a `Workspace.World`: coches, tramos y obstáculos.
Cuando un coche supere el umbral en Z local, el servidor coordinará una única
traslación global `(0, 0, -shiftZ)`, con `shiftZ` igual a la Z local del coche que
la dispara, para llevarlo a Z = 0. Se aplica una sola vez a cada objeto, evitando
trasladar también por separado los hijos de un modelo ya trasladado. En un mundo
compartido se trasladan **todos** los coches con el mismo valor, no uno por jugador.

El servidor conservará un desplazamiento acumulado del origen:
`Z lógico = Z local + desplazamiento acumulado`. Incrementa el acumulado en
`shiftZ` al recentrar; no cambian distancias recorridas, velocidad, carriles,
identificadores, inicios lógicos de tramos ni separaciones. Las referencias de
cámara y cachés espaciales deberán acompañar la traslación sin interpretarla como
avance, colisión o teletransporte del jugador. Este protocolo deberá implementarse
y verificarse en Studio en la épica de movimiento; no se migra hoy `Workspace.Track`.
Si una partida empieza tras un recentrado, su distancia recorrida es la diferencia
entre su Z lógica actual y la Z lógica de salida, no la Z lógica absoluta.

## Contrato de tramos

`Road` será el dueño del ciclo de vida. Un tramo representa el intervalo lógico
`[startDistance, startDistance + length)` y cubre todo el ancho de la calzada.
Los inicios son consecutivos, sin huecos ni solapes; el primero empieza en 0 y
cubre el origen. `length = Config.SEGMENT_LENGTH` (120).

| Dato | Tipo | Significado |
|---|---|---|
| `segmentId` | string no vacío | Identidad única por activación; no reutilizar al sacar una pieza del pool |
| `startDistance` | número finito, ≥ 0 | Inicio longitudinal lógico en studs, independiente del recentrado |
| `length` | número finito, > 0 | Largo fijo de Config |

Sea `p` la Z lógica del coche (no su distancia recorrida desde que empezó la partida).
Se completan tramos enteros hasta cubrir al menos `p + SPAWN_AHEAD`; el último
puede sobrepasar 400 studs. Solo se recicla si
`startDistance + length < p - RECYCLE_BEHIND`, nunca por su punto inicial.
En un mundo compartido, la cobertura debe servir a todos los coches activos y un
tramo solo se recicla si su final queda detrás de **todos** ellos por ese margen.

Avisos **internos del servidor**, no peticiones de red ni remotos nuevos:

| Aviso | Emisor → consumidores | Datos | Orden |
|---|---|---|---|
| `SegmentCreated` | `Road` → `Obstacles`, `Match` | `segmentId`, `startDistance`, `length` | Una vez por activación, después de colocar el suelo y registrar el tramo |
| `SegmentRecycled` | `Road` → `Obstacles`, `Match` | Los mismos | Una vez, antes de retirar/reutilizar la pieza; los consumidores limpian obstáculos y referencias de forma síncrona |

`Road` valida identidad, números finitos, continuidad y ventana de cobertura.
El recentrado no crea ni recicla tramos y no emite estos avisos.

## Contrato de obstáculos y detección

Cada raíz de obstáculo (una `BasePart` o un `Model` con una parte de referencia
explícita para su caja) llevará la etiqueta CollectionService **`Obstacle`**.
No etiquetar también sus hijos: una raíz equivale a un obstáculo.

| Atributo en la raíz | Tipo y valores |
|---|---|
| `Kind` | string: `Car`, `Truck`, `Pedestrian`, `Dog`, `Cow` o `Ball` |
| `Lane` | entero de 1 a `Config.LANE_COUNT`; usa `LANE_X` |
| `ObstacleId` | string no vacío, único por activación |
| `SegmentId` | string del tramo vivo al que pertenece |

El tipo `Contracts.Obstacle` usa exactamente `ObstacleId`, `SegmentId`, `Kind`
y `Lane`, como estos atributos. Los payloads de eventos conservan `obstacleId`
y los avisos de tramos, `segmentId`: son representaciones distintas y su
conversión debe ser explícita.

`Obstacles` será el dueño de altas y bajas, reaccionará a los avisos de `Road` y
validará etiqueta, atributos, dimensiones y pertenencia a un tramo. Todos sus
componentes serán inicialmente estáticos/anclados. Se colocan íntegramente dentro
del carril y del tramo; al reciclar, se retiran etiqueta y referencias antes de
reutilizar la raíz con nueva identidad.

### Lo que cruza la carretera

`Pedestrian`, `Dog`, `Cow` y `Ball` pueden cruzar de un carril a otro, o de borde a
borde, con `Obstacles.cross`. Son obstáculos normales salvo en esto:

- **Avisan antes.** Esperan en el sitio con un «!» encima `CROSS_WARNING` segundos y
  luego cruzan a su velocidad (`CROSS_SPEED`); los dos valores están en
  `src/server/Constants.luau`. Quien llama a `cross` elige el momento y una Z sin
  otros obstáculos: no se comprueba.
- **Salen del carril.** Esperan fuera de la calzada y al pasar de un carril a otro
  pisan los dos. En Z sí caben enteros en su tramo.
- **Solo cambia su X.** Al cruzar van de lado: su caja gira 90° y el largo queda en X.
  El modelo da saltitos, pero la caja no se levanta del suelo.
- **`Lane` se actualiza en cada paso** con la regla de «Carril durante la transición».
  Fuera de la calzada vale el carril del borde más cercano: para saber si hay choque
  se mide el contacto de hitboxes, no el carril.
- El borde izquierdo cuenta como carril 0 (X = +24) y el derecho como 4 (X = −24),
  **solo como origen o destino de un cruce**: `Lane` nunca vale 0 ni 4.
- Al llegar se quedan quietos en el otro lado hasta que se reciclan.
- Estilo caricaturesco, sin sangre y **sin premio**: ninguno genera `NearMiss`.

**Hitbox:** caja orientada como la parte de referencia, mismo centro, dimensiones
`parte.Size - (1, 1, 1)` studs: se resta `HITBOX_INSET` por cada cara opuesta.
La parte debe medir más de 1 stud en cada eje para que la caja sea positiva.
No se reduce el tamaño visual ni se aplica la reducción dos veces a un modelo.
El coche usa la misma regla. Por ejemplo, una caja de camión de 10 × 10 × 30
da una hitbox de 9 × 9 × 29.

**Collision:** contacto o solape de hitboxes, confirmado por el servidor.
**NearMiss:** al terminar de rebasar un obstáculo por completo (la parte trasera
del coche cruza el frente del obstáculo hacia +Z), se considera la separación
mínima no negativa entre las superficies de sus hitboxes durante el paso.
Debe ser estrictamente menor que `NEAR_MISS_DISTANCE`, no haber habido contacto
y el obstáculo debe tener `Config.NEAR_MISS_KINDS[Kind] == true` y estar en un
carril contiguo al del coche en el instante de menor separación
(`abs(laneCoche - Lane) == 1`). No es distancia entre centros.
Cada obstáculo puede generar como máximo un casi-choque por partida; una colisión
lo excluye. El servidor guarda esa identidad aunque la raíz se recicle.

**Decisión de alcance:** solo `Car` y `Truck` generan `NearMiss`; lo que cruza
queda excluido, incluso durante un cambio de carril. No se descentran los
obstáculos ni se aumenta el umbral para compensarlo. Con ambos centros en
`LANE_X` de carriles contiguos, la separación lateral entre hitboxes es
`LANE_WIDTH - (CAR_WIDTH - 2 * HITBOX_INSET) / 2
- (anchoObstaculo - 2 * HITBOX_INSET) / 2`: 5 studs para coche, 4 para camión
y 8 para peatón. Los dos primeros quedan bajo 6; el tercero no.
`tests/specs/Config.spec.luau` comprueba cada Kind y cada par de carriles contiguos.

**Carril durante la transición:** en cada instante se usa el índice cuyo centro
`LANE_X` tiene menor distancia absoluta a la X del centro del coche, calculada
por el servidor. En empate se elige el menor índice, no el carril de origen ni
el destino solicitado por el cliente. Por ejemplo, X = +6 pertenece al carril 1
y X = −6 al 2. Para `NearMiss` se guarda ese carril en el instante de separación
mínima; si el mismo mínimo se alcanza varias veces, se toma la primera en orden
temporal. Esta regla no cambia el atributo `Lane` de los obstáculos quietos (el de
lo que cruza sí la sigue) ni sustituye la medición geométrica de separación o contacto.

## Tabla de eventos de partida y móvil

Todos los datos son payloads planos definidos en `Contracts.luau`. Campos comunes:
`runId: string` no vacío y `sequence: integer` positivo y estrictamente creciente
por emisor y partida. Para mensajes del cliente el servidor obtiene el jugador
de la conexión, **nunca de un `userId` del payload**. Rechaza partidas ajenas,
inactivas, campos inesperados, tipos incorrectos, números NaN/infinitos y
secuencias repetidas o anteriores antes de cambiar estado. Los mensajes se
procesan en orden. Los avisos del servidor se destinan al cliente de esa partida.

**Rate limiting obligatorio por jugador:** los cuatro eventos cliente→servidor
deben limitarse en el servidor antes de cambiar estado, acreditar premios o
escribir datos. Se requiere un presupuesto agregado por jugador para evitar
eludirlo alternando eventos, además de límites por evento. Las peticiones
rechazadas también consumen presupuesto; no se encolan para ejecutarlas después.
Los límites y ráfagas permitidas se fijarán en constantes del servidor y tendrán
pruebas antes de habilitar cualquier remoto. `ServerChecks` declara esta
obligación, no un control ya implementado.

| Evento | Quién emite → recibe | Datos además de `runId`, `sequence` | Qué valida/calcula el servidor |
|---|---|---|---|
| `RunStarted` | Servidor (`Match`) → cliente | `distance: number`, `speed: number`, `lane: Lane` | No hay partida activa; asigna ID y empieza con distancia 0, `INITIAL_SPEED` y `LANE_START` |
| `RunEnded` | Servidor (`Match`) → cliente | `distance: number`, `reason: "Collision" \| "Quit"` | Partida activa, motivo permitido y distancia autoritativa; termina una sola vez |
| `Collision` | Servidor (`Obstacles`, coordinado con `Match`) → cliente | `obstacleId: string`, `lane: Lane`, `distance: number` | Obstáculo vivo de la partida, carril válido y contacto real de hitboxes; una vez por obstáculo |
| `NearMiss` | Servidor (`Obstacles`) → cliente | `obstacleId: string`, `lane: Lane`, `distance: number`, `clearance: number` | Solo Kind habilitado, paso completo, carril contiguo según X y desempate definido, separación mínima finita menor de 6, sin colisión y sin premio previo |
| `PhoneRaised` | Cliente (`Phone`) → servidor | Ninguno | Partida propia activa y transición de bajado a subido |
| `PhoneLowered` | Cliente (`Phone`) → servidor | Ninguno | Partida propia activa y transición de subido a bajado |
| `VideoWatched` | Cliente (`Phone`) → servidor | `videoId: string`, `watchedSeconds: number` | Vídeo conocido del catálogo, móvil subido y tiempo positivo finito no mayor al tiempo transcurrido elegible que el servidor aún no ha acreditado |
| `VideoLiked` | Cliente (`Phone`) → servidor | `videoId: string`, `liked: boolean` | Vídeo conocido, móvil subido y estado idempotente por jugador/vídeo; no aceptar incrementos de contador enviados por el cliente |

En colisión y casi-choque, `lane` es el carril del obstáculo; `distance` es el avance
total del coche. Al colisionar se emitirá `Collision` y después `RunEnded` con
motivo `Collision`; no se contabilizan más eventos de juego tras finalizar.
`Quit` representa salida/abandono; si el cliente ya se desconectó, la finalización
es interna y no depende de entregarle el aviso.

`VideoWatched` informa segundos nuevos desde el informe anterior, no un acumulado
recompensable otra vez. El servidor acota el total agregado por su propio reloj,
solo durante intervalos con móvil subido y partida activa; descuenta lo acreditado
y cierra el intervalo al bajar el móvil o terminar. Un like expresa el estado
deseado: repetir `liked = true` no suma otro like.
Estas validaciones limitan fraude, pero no prueban que una persona miró el vídeo.
No se fija aún un mínimo de segundos para premios, transporte ni valores
numéricos de frecuencia o ráfaga; requerirán contrato y pruebas antes de habilitar
remotos o recompensas. El rate limiting por jugador sí es obligatorio desde este
contrato, aunque los números sigan pendientes.
Los eventos heredados `RaceEvent` (`Checkpoint`, `Finish`, `Respawn`) siguen
vigentes en el prototipo y no se reemplazan en esta tarea.

### Revisión anti-exploits pendiente antes de implementar remotos

**TODO(seguridad): revisión profunda obligatoria.** No hay hoy remotos de estos
cuatro eventos, por lo que esto no describe una vulnerabilidad explotable actual.
La idempotencia no frena `liked = true/false` alternados ni subir/bajar el móvil
en bucle: cada transición puede ser válida y aun así agotar CPU o escrituras.
Revisar presupuestos agregados y por evento, ráfagas, replay/secuencias,
suplantación de partida, tiempos manipulados, payloads excesivos y limpieza
de contadores al desconectar sin permitir reiniciarlos al cambiar de partida.
Verificar que tráfico inválido o limitado no genera premios, trabajo diferido
ni escrituras; agrupar persistencia fuera del handler y respetar el presupuesto
de DataStore. El cliente nunca es autoridad sobre actividad vista o recompensas.

La implementación futura deberá tener pruebas unitarias de límites y transiciones,
y una prueba manual multicliente en Studio con ráfagas, alternancia de los cuatro
eventos, desconexión y latencia. El catálogo por sí solo no acredita protección
anti-exploits ni sustituye esa revisión.

## Aceptación y revisión de DOO-27

- Config y contratos: definidos, sin implementar los sistemas futuros.
- Pruebas automáticas: comprobar medidas, camión en carril, hitboxes positivas,
  ventana de carretera, constantes de progresión y catálogo de eventos.
- Prueba manual futura en Studio: ajustar medidas y velocidades; verificar paso
  contiguo con separación justo menor/igual/mayor de 6, colisiones, generación sin
  huecos y recentrado coherente de todos los coches, cámara y obstáculos sin
  reiniciar distancia ni progresión. No es ejecutable aún: los sistemas no existen.
- Revisión de las otras tres personas del equipo: **pendiente**; registrar sus
  aprobaciones en el PR, sin sustituirlas por revisiones automáticas.
- CI del commit final: **pendiente** hasta publicar la rama y ejecutar los workflows.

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
| A/D y flechas para cambiar de carril | Lista la petición (`src/client/LaneInput.luau`), sin conectar: falta el sistema de carriles y hoy A/D giran el coche (`src/client/Drive.luau`) | Conducción en primera persona |
| Deslizar a los lados para cambiar de carril | Igual: lista la petición, sin conectar | Conducción en primera persona |
| W/S para pasar reels | Pendiente: hoy W/S aceleran y frenan, y quedan libres cuando el avance sea automático | Móvil y contenido |

Con mando, hoy Y sube el móvil y X da like. El mando no forma parte de este contrato.

### Conectar los controles de carril

`LaneInput` solo pide `"Left"` o `"Right"`; en qué carril va el coche y qué pasa en los bordes lo decide el
sistema de carriles:

```lua
local stop = LaneInput.start(playerGui, function(intent)
	-- intent: "Left" o "Right", una vez por pulsación o deslizamiento
end)
```

Mientras está encendido, A, D, ← y → no llegan a los controles por defecto: el coche no gira con ellas y las
flechas no mueven la cámara. `stop()` lo apaga y se las devuelve.

Para probarlo sin el sistema de carriles, pon `LANE_INPUT_DEMO = true` en `Config` (no lo subas así) y dale a
Play: en pantalla sale el carril pedido. En táctil, elige un teléfono en el emulador de dispositivos de Studio y
desliza con el ratón: fuera del móvil cambia de carril y, si empiezas sobre el móvil, no.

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
