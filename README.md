# DoomDriving

Juego de Roblox. Código sincronizado con [Rojo](https://rojo.space).

## Instalación (una sola vez)

1. Instala **Git** y (opcional) **VS Code** con la extensión **Rojo**.
2. Instala **Rokit** (https://github.com/rojo-rbx/rokit/releases) y ejecuta `rokit self-install`.
3. Instala el **plugin de Rojo** en Roblox Studio (Creator Store).
4. Clona el repo y, dentro de la carpeta, ejecuta:
   ```
    rokit install
    ```

5. Verifica que las herramientas estén disponibles en una terminal nueva:

   ```sh
   rojo --version
   selene --version
   stylua --version
   lune --version
   ```

   Rokit instala las versiones fijadas en `rokit.toml`. Si no se reconocen los
   comandos en Windows, comprueba que `%USERPROFILE%\.rokit\bin` esté en `PATH`.
   No hace falta instalar Python para construir el juego o ejecutar sus pruebas;
   Python y uv se usan únicamente para Graphify.

6. Ejecuta las comprobaciones de la sección **Integración continua** antes de
   empezar a trabajar. El proyecto debe poder construirse sin credenciales de Roblox.

## Para trabajar

1. `git pull`
2. `rojo serve` (o en VS Code: Ctrl+Shift+P → Rojo: Open menu → Start)
3. En Studio, abre el lugar del juego y pulsa **Connect** en el plugin de Rojo.

## Práctica de desarrollo: TDD

Usaremos **TDD (Test-Driven Development)** para nuevas funcionalidades y correcciones:
primero definimos el comportamiento mediante una prueba y después escribimos el código.

1. **Rojo:** escribe una prueba pequeña para el comportamiento esperado, o un caso
   que reproduzca el bug. Ejecútala y comprueba que falla por el motivo esperado.
2. **Verde:** implementa únicamente lo necesario para que la prueba pase.
3. **Refactorizar:** mejora el código y las pruebas sin cambiar el comportamiento,
   ejecutando de nuevo la suite para mantenerla en verde.
4. Repite el ciclo en incrementos pequeños antes de abrir el PR.

Las suites unitarias de Luau se escribirán con **TestEZ**. Mantendremos las
comprobaciones de integración con Lune y separaremos las reglas puras de las
dependencias del motor para poder probarlas sin simular todo Roblox.

Antes de pedir revisión, ejecuta las pruebas localmente, comprueba formato y
análisis estático, y describe en el PR los casos cubiertos y las limitaciones.
No basta con escribir los tests después de implementar para considerar el cambio TDD.
La ejecución automática de TestEZ tras aprobar un PR no reemplaza el ciclo local
de desarrollo ni las pruebas de jugabilidad, física y red en Roblox Studio.

## Integración continua (GitHub Actions)

El workflow `.github/workflows/ci.yml` se ejecuta en cada push y pull request.
También se puede ejecutar manualmente desde la pestaña **Actions** de GitHub.

- Instala las versiones de Rojo, Selene, StyLua y Lune definidas en `rokit.toml`.
- Comprueba el formato con StyLua y analiza el código con Selene.
- Construye un lugar con Rojo y ejecuta las pruebas de integración sobre ese lugar.
- Valida las interfaces mínimas de los seis módulos vacíos incluidos en el build.
- Solo si las comprobaciones pasan, guarda el artefacto descargable durante 7 días.

Para ejecutar las mismas comprobaciones localmente, después de `rokit install`:

```sh
stylua --check src tests
selene src tests
rojo build default.project.json --output DoomDriving.rbxlx
lune run tests/integration
lune run tests/modules
```

Si falla el formato, ejecuta `stylua src tests` y revisa los cambios antes de subirlos.
Los scripts usan saltos de línea LF, definidos también en `.gitattributes`.

### Cobertura de integración

`tests/integration.luau` abre el archivo generado por Rojo y comprueba:

- La ubicación y clase de los scripts de servidor, cliente y módulos compartidos.
- La existencia de la carpeta `ReplicatedStorage.Shared.Assets`.
- Que cada archivo Luau/Lua de las carpetas sincronizadas esté incluido, sin cambios
  de contenido, duplicados ni scripts inesperados.
- Que las rutas `require(script.*)` y `require(ReplicatedStorage.*)` actuales
  resuelvan a módulos existentes, y que los campos usados de `Config` y de los
  `Constants` de cliente y servidor existan.
- Que los mensajes `Checkpoint`, `Finish` y `Respawn` coincidan entre servidor y cliente.
- El módulo real de checkpoints del build: orden, duplicados, tiempos mínimos,
  meta y continuación tras respawn mediante una secuencia de prueba.
- Que cada `UIIcons.CLAVE` usada exista en `src/client/UIIcons.luau` y que `PHONE_BENCH` y
  `LANE_INPUT_DEMO` estén apagados.

Las comprobaciones de rutas y mensajes son estáticas y cubren los patrones actuales;
si se adopta otro patrón, hay que ampliar las pruebas. No ejecutan `Race.start` ni
simulan la física, red o ciclo de vida de jugadores. Tampoco garantizan ausencia
de todos los bugs ni de conflictos de merge. En pull requests, GitHub comprueba
por defecto el resultado de combinar la rama con su base cuando puede hacerlo.

Para exigir CI antes de integrar cambios, configura una regla de protección de
`main` en GitHub y requiere la comprobación **Validar y construir**.

El artefacto se descarga desde la ejecución del workflow en **Actions**. Solo contiene
lo definido en `default.project.json`: **no incluye los mapas o builds de Team Create**.
El workflow no publica en Roblox ni necesita credenciales de Roblox; las pruebas de
jugabilidad se siguen realizando en Roblox Studio.

### Módulos e interfaces iniciales

Los siguientes `ModuleScript` son **esqueletos sin lógica**. Cada uno exporta su
tipo Luau `Interface` y devuelve una tabla con funciones vacías:

| Función | Firma | Responsabilidad futura |
|---|---|---|
| `init` | `() -> ()` | Preparar el módulo |
| `start` | `() -> ()` | Activar el sistema |
| `destroy` | `() -> ()` | Liberar sus recursos |

Se llaman con punto (`Modulo.init()`), sin argumentos ni valores de retorno.
Estas interfaces son contratos de código, no pantallas ni elementos gráficos.

| Sistema | Archivo | Relación con la implementación actual |
|---|---|---|
| Conducción | `src/client/Driving.luau` | `Drive` sigue activo |
| Carretera | `src/server/Road.luau` | `Track` sigue activo |
| Partida | `src/server/Match.luau` | `Race` sigue activo |
| HUD | `src/client/HUD.luau` | Permanece en `init.client.luau` |
| Móvil | `src/client/Mobile.luau` | `Phone` sigue activo; es el teléfono del juego |
| Perfil | `src/server/Profile.luau` | Sin persistencia implementada |

No se cargan desde los puntos de entrada todavía: no reemplazan los sistemas
actuales ni crean conexiones, UI, instancias o guardados. La migración de lógica
se realizará por separado. Los vehículos siguen gestionados por `Vehicles`.

`tests/modules.luau` carga los seis esqueletos desde el lugar construido, en un
entorno sin dependencias, comprueba los métodos públicos y ejecuta su ciclo de
vida repetidamente. Estas pruebas validan la API en ejecución, no sustituyen un
análisis estático de tipos ni pruebas de jugabilidad.

### Obstáculos

`src/server/Obstacles.luau` crea coches y camiones provisionales en un carril, hace cruzar a peatones, animales y
objetos, y los puede reciclar al quedar atrás (con `update`, que el juego aún no llama). Las medidas salen de `Config`. La lógica está en `src/server/ObstaclePool.luau` y su ciclo de vida en `src/server/ObstacleField.luau`. Al dar a
Play ya salen en la pista provisional: `Track` los coloca donde dice `src/server/TrackLayout.luau`.

| Función | Qué hace |
|---|---|
| `init()` | Crea `Workspace.World.Obstacles` |
| `spawn(kind, lane, z, segmentId)` | Coloca un obstáculo quieto en el carril 1, 2 o 3 de un tramo |
| `cross(kind, from, to, z, segmentId)` | Hace cruzar a un `"Pedestrian"`, `"Dog"`, `"Cow"` o `"Ball"` de un carril a otro; 0 es el borde izquierdo y 4 el derecho. Avisa con un «!» antes de salir |
| `step(dt)` | Avanza los cruces. Todavía no lo llama el juego, solo la [escena de prueba](tests/README.md#escena-de-prueba) |
| `update(playerZ)` | Recicla los que quedaron atrás de esa distancia. Todavía no lo llama el juego: lo hará la carretera infinita |
| `destroy()` | Lo quita todo |

Cada obstáculo es una `Part` con la etiqueta `Obstacle` y los atributos `Kind`, `Lane`,
`ObstacleId` y `SegmentId` de [`docs/contratos.md`](docs/contratos.md).
Para colocar otros a mano en Studio, pega esto en la barra de comandos:

```lua
local O = require(game.ServerScriptService.Server.Obstacles) O.init() for i = 1, 9 do O.spawn(if i % 2 == 0 then "Truck" else "Car", i % 3 + 1, i * 45, "prueba") end
```

Después, `O.update(300)` simula que el jugador va por Z = 300 (en la misma línea, porque
`O` no se conserva entre comandos).

Prueba manual en Studio, porque TestEZ no simula física ni servicios:

1. Dale a Play: salen carros y camiones en los carriles, dentro de `Workspace.World.Obstacles`.
2. Choca contra uno: el carro se para contra su caja invisible.
3. Cáete o vuélcate después de un checkpoint: reapareces en el carril central sin nada encima.
4. Salta la rampa a más de 90 studs/s: llegas al otro lado.
5. En el servidor, borra `Workspace.Track` y ejecuta `require(game.ServerScriptService.Server.Track).build()`:
   no quedan obstáculos repetidos.

### Tramo de carretera y niebla

`src/server/RoadSegment.luau` construye un tramo con su suelo, sus dos bordes y las marcas
entre carriles. Las medidas salen de `Config` (`ROAD_WIDTH`, `ROAD_Y`, `LANE_X`, `SEGMENT_LENGTH`, `SPAWN_AHEAD`).
Un tema (`RoadSegment.THEMES`) cambia colores y materiales sin tocar las medidas.
Todavía no lo usa el juego: lo llamará `Road` cuando genere la carretera infinita.

La niebla la pone `RoadSegment.applyFog(Lighting, Config)`. Se cierra en `SPAWN_AHEAD`, que es
hasta donde hay tramos garantizados, y el suelo de cada tramo llega a los lados hasta esa misma
distancia. No va en `default.project.json` porque ahí cambiaría también la pista provisional de
`Track`: la llamará `Road` cuando la sustituya.

Prueba manual en Studio, porque TestEZ no dibuja nada:

1. Pega esto en la barra de comandos y mira que salen cinco tramos seguidos, sin huecos:

   ```lua
   local S = require(game.ServerScriptService.Server.RoadSegment) local C = require(game.ReplicatedStorage.Shared.Config) S.applyFog(game.Lighting, C) for i = 0, 4 do S.build(C, workspace, i * C.SEGMENT_LENGTH, "prueba-" .. i) end
   ```

2. Colócate sobre el primero mirando hacia +Z: el final del último tramo no se ve, lo tapa la niebla.
3. Borra el último tramo: desde el primero no se nota.

## TDD con TestEZ

Las pruebas unitarias usan **TestEZ**, con una copia versionada y fijada en
`tests/vendor/`. El runner de Lune carga los módulos del lugar de pruebas construido
por Rojo; no necesita Python, Wally, Studio ni credenciales de Roblox.

Desde la raíz del repositorio, después de `rokit install`:

```sh
lune run tests/unit
lune run tests/runner-checks
```

La primera suite prueba `CheckpointRules`: orden, duplicados, límites temporales y
continuación con un reloj reiniciado por el llamador. No prueba el respawn real de
`Race` ni simula física, `Touched`, replicación o servicios de Roblox.

La suite `ObstaclePool` cubre los obstáculos: etiqueta y atributos, tamaño, que ninguna
pieza se salga de su carril, el reciclado con una distancia simulada y los cruces: aviso previo,
que la caja y sus piezas se muevan juntas y que `Lane` siga al obstáculo. No prueba choques.

La suite `Crossing` cubre el cálculo de un cruce: dónde está y qué carril ocupa en cada momento.

La suite `ObstacleField` cubre el ciclo de vida: `init` y `destroy` repetidos, volver a empezar,
reutilizar la carpeta que ya exista y que ningún `ObstacleId` se repita en el mismo mundo.

La suite `TrackLayout` cubre dónde van los carros y camiones de la pista provisional: que
siempre quede un carril libre, que no tapen la rampa ni el carril donde se reaparece, y que
haya sitio para cambiar de carril entre filas.

Las suites `PhoneRules` y `UIIcons` cubren el móvil: qué icono, color y contador enseña
el corazón con y sin like, la animación a 15 fps con el móvil bajado, la vuelta del feed
al pasar del último clip, y las claves y el formato de los IDs de los iconos. No prueban
la interfaz ni que las imágenes carguen: eso se comprueba en Studio.

La suite `ObstaclePatterns` genera 20 000 filas de obstáculos con distintas velocidades y
dificultades y comprueba que siempre se puede pasar: ninguna fila bloquea los 3 carriles y
da tiempo a cambiar de carril, también si el coche acelera entre una fila y la siguiente. El tiempo de cambio y el de reacción son de mentira hasta
que se midan en Studio. El generador todavía no está conectado a la partida.

El ciclo TDD es: escribir un caso que falle, ejecutar `lune run tests/unit`,
implementar lo mínimo para pasarlo y refactorizar manteniendo los tests en verde.
Los detalles para añadir suites están en [`tests/README.md`](tests/README.md).

### GitHub Actions: solo después de aprobar el PR

`.github/workflows/testez-approved.yml` ejecuta TestEZ únicamente al recibir una
revisión **APPROVED** para el commit actual, de un revisor con permiso de escritura.
Comprueba que el PR siga abierto, no sea borrador y conserve la aprobación y el SHA
antes y después de las pruebas. El checkout usa el commit aprobado, no una rama
mutable. No utiliza secretos de Roblox ni permisos de escritura en el token.

El CI habitual sigue ejecutándose en push y PR; no lanza el runner unitario.
Los comentarios, rechazos y aprobaciones de commits antiguos no ejecutan TestEZ
ni generan el check obligatorio como un job omitido exitoso.

**Configuración necesaria en GitHub (no se aplica al editar el YAML):**

En **Settings → Branches / Rules → Rulesets**, protege `main` con:

1. Pull request obligatorio y al menos **una aprobación**.
2. **Dismiss stale pull request approvals when new commits are pushed**.
3. **Require approval of the most recent reviewable push**.
4. Checks obligatorios: **Validar y construir** y **TestEZ aprobado**
   (selecciona GitHub Actions como fuente esperada).
5. Rama actualizada antes del merge y sin bypass de estas reglas para quienes
   deban quedar sujetos a ellas.

El check `TestEZ aprobado` debe haber aparecido al menos una vez para seleccionarlo
en la interfaz. No selecciones `TestEZ sin ejecución`: es solo el nombre del job
omitido para revisiones que no autorizan pruebas.
Si se añaden commits, hay que aprobar el nuevo commit y volver a pasar TestEZ.
No actives auto-merge sin estas reglas: el workflow por sí solo no bloquea merges.

Los forks pueden requerir autorización adicional para ejecutar Actions; esa
autorización **no sustituye** la aprobación del código. Esta configuración no está
preparada para merge queue (`merge_group`); requeriría un flujo específico.

## Graphify (administración del conocimiento del repositorio)

[Graphify](https://github.com/Graphify-Labs/graphify) genera grafos de conocimiento,
informes y visualizaciones. **No es un panel de administración de Roblox** y no
forma parte de las validaciones de CI.

### Instalar el entorno de Graphify (Windows)

1. Instala [uv](https://docs.astral.sh/uv/getting-started/installation/) y confirma
   `uv --version` en una terminal nueva.
2. Instala y configura **uno** de estos clientes:
   [OpenCode](https://opencode.ai/docs/) con tu proveedor/modelo, o
   [Claude Code](https://code.claude.com/docs/) con su autenticación.
3. Desde la raíz del repositorio ejecuta:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .graphify/tools/setup.ps1
   ```

El instalador descarga las dependencias y copia la skill local de Claude. La
skill adaptada para OpenCode y su comando ya se incluyen en el repositorio.
Para comprobar la instalación sin generar un grafo ni consumir tokens:

```powershell
& .\.graphify\.venv\Scripts\python.exe -c "import graphify; from graphify.cluster import cluster; print('Graphify OK')"
& .\.graphify\.venv\Scripts\python.exe .graphify/tools/prepare_corpus.py
```

### Usar desde OpenCode

Abre OpenCode en la raíz del repositorio. Selecciona el agente **Build** para
generar o actualizar archivos y ejecuta:

```text
/graphify
```

Espera a que termine la extracción y la generación de los resultados. Preparar el
corpus por sí solo **no crea el HTML ni el informe**. Después puedes usar:

```text
/graphify .graphify/corpus --update
/graphify query "¿Qué módulos participan en la carrera?"
/graphify explain "Config"
/graphify path "Race" "Vehicles"
```

| Comando | Para qué sirve |
|---|---|
| `/graphify` | Preparar el corpus y generar el grafo completo |
| `/graphify .graphify/corpus --update` | Preparar el corpus y actualizar el grafo existente con los cambios |
| `/graphify query "pregunta"` | Consultar relaciones registradas en el grafo |
| `/graphify explain "concepto"` | Explicar un componente y sus conexiones |
| `/graphify path "origen" "destino"` | Buscar una conexión entre dos conceptos |

Las consultas necesitan un grafo generado previamente. Sus respuestas se basan
en ese grafo, que puede estar desactualizado respecto al código.

El comando `.opencode/commands/graphify.md` carga la skill de
`.opencode/skills/graphify/SKILL.md`, que adapta el flujo upstream al modelo y
herramientas de OpenCode. **No necesitas Claude Code ni una cuenta de Anthropic**
para esta opción. La skill usa directamente el Python del entorno aislado, sin
necesidad de activarlo. Si no aparece el comando, utiliza `/reload`.

La primera ejecución prepara `.graphify/corpus/`: copias Markdown de los scripts,
el README y el proyecto Rojo, con su ruta de origen. Así los scripts Luau pueden
participar en la **extracción semántica**, aunque Graphify no tenga un parser AST
de Luau. No se modifica ningún archivo del juego. Tras eliminar o mover módulos,
haz una reconstrucción completa con `/graphify`, para evitar nodos obsoletos.

### Cómo se integra con el código

Graphify es una herramienta de apoyo al desarrollo; **no es una dependencia del
juego**. El flujo es:

```text
src/**/*.luau, src/**/*.lua + README.md + default.project.json
                         |
           .graphify/tools/prepare_corpus.py
                         |
                .graphify/corpus/*.md
                         |
       /graphify: extracción semántica con el modelo
                         |
          .graphify/output/: grafo, informe y visualización
```

- El exportador lee los scripts dentro de `src/` y añade el README y el proyecto
  Rojo. Cada copia Markdown incluye `source_file` con la ruta del archivo original.
- No modifica scripts, no sincroniza con Studio y no cambia el lugar de Roblox.
- La skill utiliza esas copias para identificar componentes y relaciones, por
  ejemplo entre `Race`, `Vehicles`, `Track`, `Config` y el cliente.
- `tests/`, `.github/workflows/` y `.graphify/tools/` no se exportan por defecto; pueden
  aparecer como conceptos documentados en el README, pero eso no equivale a
  analizar sus implementaciones.
- Los mapas de Team Create, modelos de Blender y archivos locales de Roblox
  quedan fuera de este corpus.

**Flujo recomendado al cambiar código:**

1. Consulta el grafo para localizar componentes relacionados con tu cambio.
2. Edita los archivos originales de `src/`, no las copias de `.graphify/corpus/`.
3. Ejecuta las comprobaciones de **Integración continua** y prueba la jugabilidad
   en Roblox Studio cuando corresponda.
4. Actualiza el grafo con `/graphify .graphify/corpus --update`. Si moviste o
   eliminaste módulos, reconstruye con `/graphify`.
5. Revisa el informe y las referencias originales antes de tomar decisiones.

La actualización no es automática al guardar o hacer commit. El hook de contexto
descrito abajo no ejecuta extracción ni instala un watcher. En OpenCode, la skill
vuelve a preparar el corpus antes de generar o actualizar el grafo.

### Política y hooks para todos los agentes

La política única está en `.graphify/tools/agent-policy.md`. `AGENTS.md` dirige a
ella a los clientes compatibles, y el plugin local `.opencode/plugins/graphify/`
la incorpora automáticamente en OpenCode **2.4.5 / V2**:

- Hooks `context`, `compaction` y `generate`, sin listas de agentes ni proveedores.
  Incluye Build, Plan, agentes personalizados y subagentes en este worktree.
  No se añade a la generación de títulos.
- Lee la política y comprueba la existencia del grafo y Python en el directorio
  de la sesión en cada llamada. No carga el grafo completo ni asegura su vigencia.
- No altera permisos, herramientas ni modelos; no lanza Python, extracción, otros
  clientes de IA, hooks de Git ni actualizaciones automáticas.
- Si falta el grafo, el agente continúa con las fuentes. Para generarlo se sigue
  usando `/graphify`; cada worktree necesita su propio entorno y resultados.

OpenCode descubre el plugin local automáticamente; su dependencia está fijada en
`.opencode/package.json`. Si necesitas instalarla manualmente:

```powershell
npm ci --prefix .opencode --ignore-scripts
```

Usa `/reload` si el plugin no aparece. Para cambiar el comportamiento de todos
los agentes edita solo la política compartida, no cada agente.
En otros clientes, `AGENTS.md` comparte instrucciones, **no instala hooks nativos**;
si no leen ese archivo, incluye la política explícitamente en sus instrucciones.
No se modifica la configuración global ni la de Claude Code.

Pruebas offline del adaptador (Node.js 24, sin Graphify ni consumo de tokens):

```powershell
node --test .graphify/tools/test_agent_hooks.mjs
```

### Abrir el gráfico y el informe

Los resultados se guardan en `.graphify/output/`, dentro de la raíz del repositorio:

| Archivo o carpeta | Contenido |
|---|---|
| `.graphify/output/graph.html` | Gráfico interactivo para abrir en el navegador |
| `.graphify/output/GRAPH_REPORT.md` | Resumen, componentes centrales, comunidades y preguntas sugeridas |
| `.graphify/output/graph.json` | Grafo persistente utilizado para las consultas |
| `.graphify/output/obsidian/` | Notas y canvas para abrir como bóveda en Obsidian |

Desde PowerShell, situado en la raíz del repositorio:

```powershell
Start-Process .\.graphify\output\graph.html
```

Abre `.graphify/output/GRAPH_REPORT.md` en tu editor para leer el informe. Estos archivos
son locales e ignorados por Git: al clonar el repositorio tienes que generarlos.

**Si no aparecen los archivos:**

- Comprueba que la ejecución haya terminado, no solo la preparación del corpus.
- Si OpenCode está en modo **Plan**, cambia a **Build** y pide que continúe la
  generación; Plan no puede escribir el corpus ni los resultados.
- Si falta el entorno Python, ejecuta de nuevo `.graphify/tools/setup.ps1` como
  se indica en la instalación.
- Si hay una extracción guardada pero faltan HTML e informe, pide a OpenCode
  «Continúa la generación de Graphify y comprueba los archivos de salida».

### Usar desde Claude Code

Prepara el mismo corpus, activa el entorno y abre Claude Code desde esa terminal:

```powershell
& .\.graphify\.venv\Scripts\python.exe .graphify/tools/prepare_corpus.py
. .\.graphify\.venv\Scripts\Activate.ps1
claude
```

Dentro de Claude Code utiliza `/graphify .graphify/corpus` o
`/graphify .graphify/corpus --update`. Vuelve a preparar el corpus antes de actualizar.
Si PowerShell bloquea la activación, abre una terminal con
`powershell -NoProfile -ExecutionPolicy Bypass` y ejecuta allí estos comandos;
no hace falta cambiar permanentemente la política del sistema.

### Alcance y archivos generados

El instalador fija `graphifyy==0.1.15` (paquete oficial, doble `y`) y
`graspologic==3.4.4`, utiliza un entorno aislado con Python 3.12 y registra la
skill de Claude únicamente en `.claude/skills/graphify/`. Si hace falta, uv descarga Python
3.12; así se evita usar Python 3.13+ con dependencias incompatibles de Graphify.
La copia local de la skill usa `python` en lugar de `python3` para Windows.
No modifica la configuración global de Claude ni instala hooks de Git.

Los resultados quedan en `.graphify/output/` (HTML, JSON e informes) y se excluyen de
Git junto con el corpus, el entorno y la skill generada de Claude. Las definiciones
de OpenCode y los instaladores sí se versionan para compartir el entorno.
Graphify **no dispone de análisis AST nativo para Luau** en esta versión:
el grafo semántico ayuda con documentación y planificación, no sustituye las pruebas
del juego. La extracción semántica utiliza el proveedor del cliente elegido:
revisa los archivos que incluyas y el consumo de tu cuenta antes de ejecutarla.

### Una única carpeta de trabajo

```text
.graphify/
├── tools/       # Scripts y dependencias fijadas; versionados
├── .venv/       # Python aislado; local
├── corpus/      # Copias Markdown; locales
└── output/      # Grafo, HTML, informe y Obsidian; locales
    ├── cache/
    ├── memory/  # Consultas guardadas
    └── work/    # Fragmentos y temporales de extracción
```

Solo `.graphify/tools/` se guarda en Git dentro de `.graphify/`. La skill, el comando
y el plugin permanecen en `.opencode/` para su descubrimiento; `AGENTS.md` remite a
la política común sin duplicarla.
La copia opcional de la skill para Claude permanece en `.claude/skills/graphify/`.
Los scripts trabajan desde la raíz del repositorio y conservan las rutas originales
de `source_file`; no hay que mover ni modificar `src/`.

Para migrar una instalación con la distribución anterior:

```powershell
& .\.venv-graphify-py312\Scripts\python.exe .graphify/tools/migrate.py
powershell -NoProfile -ExecutionPolicy Bypass -File .graphify/tools/setup.ps1
& .\.graphify\.venv\Scripts\python.exe .graphify/tools/prepare_corpus.py
```

El migrador conserva resultados, caché, consultas y temporales, verifica su contenido
y no sobrescribe destinos existentes. El instalador recrea el entorno, no lo mueve.
Tras comprobar la instalación nueva, se puede retirar el entorno anterior.
El grafo conservado sigue siendo consultable, pero sus referencias documentales
son históricas: reconstruye con `/graphify` para actualizarlas.

## Estructura

| Carpeta | Va a | Para qué |
|---|---|---|
| `src/server` | ServerScriptService.Server | Lógica del servidor (vehículos, carretera, obstáculos, partida y guardado de perfiles) |
| `src/client` | StarterPlayer.StarterPlayerScripts.Client | Controles de conducción, cámara, HUD y teléfono del juego |
| `src/shared` | ReplicatedStorage.Shared | Config y módulos comunes |
| `src/shared/Assets` | ReplicatedStorage.Shared.Assets | Recursos compartidos sincronizados con Rojo |

Mantenemos la separación **cliente / servidor / compartido**. Dentro de cada lado,
agruparemos por funcionalidad cuando un sistema necesite varios archivos; no hace
falta crear una carpeta por cada módulo pequeño. Una misma funcionalidad puede tener
una parte cliente y otra servidor.

```text
src/
├── client/
│   ├── Constants.luau
│   └── init.client.luau
├── server/
│   ├── Constants.luau
│   └── init.server.luau
└── shared/
    ├── Assets/
    │   └── README.md
    └── Config.luau
```

El árbol muestra las carpetas base y los puntos de entrada, no todos los módulos.
Los módulos actuales conservan sus nombres y ubicaciones. Los scripts de inicio
`init.client.luau` e `init.server.luau` coordinan la carga de los sistemas.

- **Cliente:** entrada del jugador y presentación. No decide recompensas ni guarda perfiles.
- **Servidor:** reglas de partida, validaciones y datos persistentes.
- **Compartido:** configuración, tipos y utilidades que necesiten ambos lados.
  Todo lo incluido en `ReplicatedStorage` es accesible para los clientes: no guardar
  secretos ni datos privados de perfiles aquí.
- **Assets:** recursos reutilizables que deban estar disponibles para ambos lados.
  Consulta [`src/shared/Assets/README.md`](src/shared/Assets/README.md) para conocer
  los formatos y límites. No sustituye los mapas y builds de Team Create ni la
  carpeta externa de archivos fuente de Blender.

Rojo ya sincroniza todo `src/shared`; no se necesita añadir un montaje por recurso.
Los archivos Markdown documentan el repositorio y no se convierten en instancias de Roblox.

### Contratos entre épicas

Los acuerdos que comparten varias épicas (carriles, medidas, controles y entorno de la
carretera) están en [`docs/contratos.md`](docs/contratos.md). Los valores viven en
`src/shared/Config.luau`.

### Constantes

Las constantes con nombre no se declaran sueltas en cada módulo; las medidas de maquetación de un solo uso sí se quedan donde se usan. Lo que comparten cliente y servidor,
o forma parte de un contrato, va en `src/shared/Config.luau`. Lo que solo usa un lado va en
`src/client/Constants.luau` o `src/server/Constants.luau`, en una sección con el nombre del
módulo que lo usa (`Constants.Phone`, `Constants.Vehicles`). `tests/integration.luau`
comprueba que cada `Constants.Sección.CLAVE` usada exista y que cada sección corresponda a
un archivo.

### Feed del móvil (`src/shared/TikTokFeed`)

Los vídeos del móvil (`src/client/Phone.luau`) son escenas 3D animadas en bucle dentro de un
`ViewportFrame`, construidas en el cliente al mostrarse (sin archivos `.rbxm`):

- `Clips`: lista de clips (textos, contadores y IDs de sonido de la Creator Store).
- `SceneBuilder`: decorado de cada clip; `SceneScripts`: su animación y sonidos sincronizados.
- `CatFactory`, `BlockyFactory`, `Props`: personajes y decorados hechos con Parts.
- `ClipPlayer`: ciclo de vida de un clip (escena, bucle, música y efectos).

Para añadir un clip: decorado en `SceneBuilder`, animación en `SceneScripts` y entrada en `Clips`.
Música y efectos solo suenan con el móvil subido.

Reglas para quien crea clips (DOO-11; límites provisionales hasta medir en un móvil de gama baja):

- Una sola forma: escena por código en `ViewportFrame`. Nada de vídeo subido ni spritesheets.
- Los personajes se crean una vez: los gatos en `SceneBuilder` (placeholder) y se animan con
  `ctx.spawnCat`; lo que `init` crea (p. ej. un Blocky) no se crea también en el decorado.
- Hasta ~150 piezas por escena (las actuales tienen entre 85 y 118) y 8-9 s de duración.
- `update(ctx, S, t)` debe depender solo de `t`: los clips se guardan y se reinician al volver.
- Para medir un clip nuevo: `PHONE_BENCH = true` en `Config` y leer las líneas `[ClipBench]`.

Iconos del móvil: los IDs de las imágenes están en `src/client/UIIcons.luau` (navegación, corazón
con y sin like y botón táctil). Cada icono es una imagen individual, cuadrada, con el glifo blanco sobre
fondo transparente (el color se pone con `ImageColor3`); nada de hojas de sprites. Para añadir uno:
clave en `UIIcons` y su caso en `tests/specs/UIIcons.spec.luau`. Las reglas puras del móvil (estado
del like, 15 fps bajado, vuelta del feed) están en `src/client/PhoneRules.luau`.

#### Benchmark de clips (`src/client/ClipBench.luau`)

Herramienta de desarrollo, apagada por defecto. Antes de publicar el juego hay que sacar `ClipBench`
del build: hoy viaja en el cliente aunque no se ejecute (`lune run tests/integration` falla si
`PHONE_BENCH` se sube en `true`). Para usarla:

1. Pon `PHONE_BENCH = true` en `src/shared/Config.luau` (no lo subas así).
2. `rojo build default.project.json --output DoomDriving.rbxlx`, ábrelo en Studio y pulsa Play.
3. Espera unos 90 s y copia las líneas `[ClipBench]` de Output (F9 en un dispositivo real).

Imprime, por clip, el tiempo de construirlo, cambiarlo y animarlo; conduciendo, el coste de
dibujado y la memoria sin móvil, con el móvil bajado y subido; y la misma medida para las tres
formas de mostrar un clip. Resultado en PC (Roblox Studio, DOO-11):

| | Escena 3D (`ViewportFrame`) | Vídeo (`VideoFrame`) | Spritesheet |
|---|---|---|---|
| Dibujado, CPU por frame | 2,62–2,66 ms | 2,52–2,69 ms | 2,30–2,49 ms |
| Tiempo de carga | 1,2–1,5 ms | 200–650 ms | 5–6 ms en memoria |
| Memoria añadida | 2–4 MB | ~20 MB | ~26 MB |
| Descarga | 0 (solo sonidos) | el vídeo entero | ~1–4 MB por clip (estimación) |
| Coste de producir | código | 2.000 Robux por vídeo | 4 imágenes por clip |

Las tres van a 60 fps en PC. El vídeo medido es el de ejemplo de la documentación de Roblox y el
spritesheet son hojas generadas en memoria. Falta medir en un móvil de gama baja: el simulador de
dispositivos de Studio usa el hardware del PC y da los mismos números.

## Reglas

- **Código en el repo, mapas y builds en Team Create.** No editar scripts directamente en Studio.
- Trabaja en una rama (`feature/lo-que-sea`) y abre un pull request.
- Modelos de Blender (`.blend`, `.fbx`) van en la carpeta compartida, no en el repo.
- Escala: 1 stud ≈ 0,28 m.
