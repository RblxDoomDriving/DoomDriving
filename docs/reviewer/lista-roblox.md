# Lista de revisión de Roblox

Qué comprueba el reviewer de PRs (DOO-15) en un cambio de este repositorio. Es un
archivo de texto normal: lo puede leer cualquier agente o cualquier persona que
revise a mano.

El reviewer lee esta lista **de la rama base del PR**, nunca de la rama del PR. Así
un cambio no puede relajar su propia revisión.

## Qué no revisa

El CI ya comprueba el formato (StyLua), el análisis estático (Selene), el build
(Rojo) y las pruebas (Lune y TestEZ). El reviewer no repite nada de eso ni comenta
estilo, nombres o gustos.

Tampoco revisa los cambios que entran por un merge de `main`, ni
`tests/vendor/`, `.graphify/` o los archivos generados.

## Severidades y veredicto

| Severidad | Qué es | Efecto |
|---|---|---|
| **Bloqueante** | Fallo en ejecución, hueco de seguridad o pérdida de datos | Pide cambios |
| **Importante** | Fuga, problema de rendimiento o comportamiento incorrecto en un caso real | No bloquea; se lista en el resumen |
| **Menor** | Mejora opcional | No bloquea; como mucho tres por revisión |
| **Previo** | Problema que ya estaba en `main` y el PR no empeora | No bloquea; va aparte |

Regla del veredicto:

- **Pide cambios** si hay al menos un hallazgo bloqueante.
- **Aprueba** si no hay ninguno y no llegaron commits nuevos durante la revisión.
- En una re-review, un bloqueante anterior sin resolver impide aprobar.

Cada hallazgo indica archivo y línea, la severidad, qué falla con un caso concreto
(qué entrada o qué situación lo provoca) y cómo corregirlo. Un hallazgo sin caso
concreto no se publica.

## 1. Autoridad del servidor y seguridad

El servidor decide puntos, monedas, progreso, daño y guardado. El cliente pide; no
decide.

- **Todo `OnServerEvent` y `OnServerInvoke` valida lo que recibe**: el tipo de cada
  argumento con `typeof`, el rango de los números (incluidos `NaN` e infinito), la
  longitud de textos y tablas, y que el objeto nombrado pertenezca a ese jugador.
- **Límite de frecuencia** por jugador en cada remote que cueste algo o cambie estado.
- **El servidor no confía en valores calculados por el cliente**: tiempos, distancias,
  puntajes o posiciones. Los mide él o los valida contra un máximo posible.
- **Lo que simula el cliente tiene una validación equivalente en el servidor.** El
  coche se mueve en el cliente (`src/client/Drive.luau`); el servidor comprueba
  velocidad, caídas y orden de checkpoints (`src/server/Race.luau`,
  `src/server/CheckpointRules.luau`). Un cambio en un lado sin su pareja en el otro
  es bloqueante.
- **Nada sensible en `src/shared`.** Todo lo que está en `ReplicatedStorage` lo puede
  leer el cliente: ni secretos, ni datos privados de otros jugadores, ni lógica cuya
  lectura dé ventaja.
- **El propietario de red de una pieza** (`SetNetworkOwner`) se asigna a propósito, y
  el servidor valida lo que esa pieza hace.

Hoy `RaceEvent` solo va del servidor al cliente. El primer remote que reciba datos
del cliente es el cambio que más atención merece.

## 2. Fugas y ciclo de vida

- **Cada `Connect` tiene un final claro**: se desconecta, o el objeto al que está
  conectado se destruye. Una conexión a un objeto que vive toda la partida
  (`Players`, `RunService`, un servicio) hecha por jugador o por respawn es una fuga.
- **El estado por jugador se limpia en `PlayerRemoving`**: tablas indexadas por
  `Player`, coches, conexiones y temporizadores.
- **Después de `task.wait`, `task.delay` o cualquier llamada que espere**, el código
  comprueba que el jugador, el personaje y el coche siguen existiendo y siguen
  siendo los mismos. `Race.luau` lo hace comparando `state.car == car`.
- **Lo que se crea en un respawn se destruye en el siguiente.** Un coche viejo sin
  destruir, o destruido cuando ya se reemplazó, es un fallo.
- **`Destroy()` en lugar de `Parent = nil`** para lo que no se va a reutilizar.
- **Los bucles `while true` tienen una espera** y una forma de terminar cuando su
  objeto desaparece.

No marcar una conexión solo porque no tiene `Disconnect`: si el objeto se destruye,
la conexión termina con él.

## 3. Rendimiento, también en móvil

- **Nada costoso por frame** en `RenderStepped`, `Heartbeat`, `PreRender` o
  `PreSimulation`: crear instancias, `GetDescendants`, `GetChildren` sobre árboles
  grandes, `FindFirstChild` repetido, crear tablas o concatenar textos.
  `Drive.luau` recorre los hijos del coche en cada `Heartbeat`: es aceptable porque
  son pocos, pero no debe crecer.
- **Carretera, obstáculos y clips se reciclan.** Lo que se genera sin parar tiene un
  límite y se reutiliza o se destruye al quedar atrás.
- **Las búsquedas se hacen una vez** y se guardan, no en cada evento.
- **Eventos `Touched` baratos**: salir pronto si la pieza no interesa.
- **Remotes sin ráfagas**: no enviar por frame lo que basta enviar al cambiar.
- **Interfaz**: no reconstruir un `ScreenGui` o un `ViewportFrame` entero para
  cambiar un texto.
- **Sonidos y texturas** se cargan cuando hacen falta y se liberan después.

## 4. Datos y monetización

Todavía no hay guardado ni compras. Cuando existan:

- **Toda llamada a DataStore va en `pcall`**, con reintentos y espera entre ellos.
- **`UpdateAsync` en lugar de `SetAsync`** cuando el valor depende del anterior.
- **Bloqueo de sesión**: dos servidores no escriben el mismo perfil.
- **Guardado al salir y en `BindToClose`**, y autoguardado periódico.
- **Un guardado que no se hizo nunca informa de éxito.** La demo anterior devolvía
  `true` sin haber guardado.
- **Los perfiles llevan versión** (`PlayerProfile.VERSION`) y un perfil antiguo se
  migra, no se descarta.
- **`ProcessReceipt` es idempotente**: registra el `PurchaseId`, entrega una sola vez
  y devuelve `PurchaseGranted` solo después de guardar.
- **Los precios y las recompensas los decide el servidor.**

## 5. Convenciones del repositorio

- **`--!strict`** en la primera línea de cada archivo `.luau` nuevo de `src/`. Los archivos que
  ya están en `main` con `--!nonstrict` (hoy, los de `src/shared/TikTokFeed`) no se marcan;
  solo es hallazgo que un PR cree un archivo sin `--!strict` o rebaje uno que ya lo tenía.
- **Los valores de ajuste van en `src/shared/Config.luau`**, no sueltos en el código.
- **La lógica pura tiene prueba** en `tests/specs/` y entrada en
  `tests/unit.project.json`. Lógica pura es la que no necesita el motor de Roblox,
  como `CheckpointRules` o `PlayerProfile`.
- **Separación cliente, servidor y compartido**: el cliente no decide recompensas ni
  guarda perfiles.
- **Los siete módulos base** (`Driving`, `HUD`, `Mobile`, `Road`, `Obstacles`,
  `Match`, `Profile`) conservan su interfaz `init`, `start` y `destroy`.
- **`pcall` alrededor de lo que puede fallar por causas externas**: servicios de
  Roblox que usan la red, y `require` de módulos opcionales.
