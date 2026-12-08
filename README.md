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

## Integración continua (GitHub Actions)

El workflow `.github/workflows/ci.yml` se ejecuta en cada push y pull request.
También se puede ejecutar manualmente desde la pestaña **Actions** de GitHub.

- Instala las versiones de Rojo, Selene, StyLua y Lune definidas en `rokit.toml`.
- Comprueba el formato con StyLua y analiza el código con Selene.
- Construye un lugar con Rojo y ejecuta las pruebas de integración sobre ese lugar.
- Solo si las comprobaciones pasan, guarda el artefacto descargable durante 7 días.

Para ejecutar las mismas comprobaciones localmente, después de `rokit install`:

```sh
stylua --check src tests
selene src tests
rojo build default.project.json --output DoomDriving.rbxlx
lune run tests/integration
```

Si falla el formato, ejecuta `stylua src tests` y revisa los cambios antes de subirlos.
Los scripts usan saltos de línea LF, definidos también en `.gitattributes`.

### Cobertura de integración

`tests/integration.luau` abre el archivo generado por Rojo y comprueba:

- La ubicación y clase de los scripts de servidor, cliente y módulos compartidos.
- Que cada archivo Luau/Lua de las carpetas sincronizadas esté incluido, sin cambios
  de contenido, duplicados ni scripts inesperados.
- Que las rutas `require(script.*)` y `require(ReplicatedStorage.*)` actuales
  resuelvan a módulos existentes, y que los campos usados de `Config` existan.
- Que los mensajes `Checkpoint`, `Finish` y `Respawn` coincidan entre servidor y cliente.
- El módulo real de checkpoints del build: orden, duplicados, tiempos mínimos,
  meta y continuación tras respawn mediante una secuencia de prueba.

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
   powershell -NoProfile -ExecutionPolicy Bypass -File tools/graphify/setup.ps1
   ```

El instalador descarga las dependencias y copia la skill local de Claude. La
skill adaptada para OpenCode y su comando ya se incluyen en el repositorio.
Para comprobar la instalación sin generar un grafo ni consumir tokens:

```powershell
& .\.venv-graphify-py312\Scripts\python.exe -c "import graphify; from graphify.cluster import cluster; print('Graphify OK')"
& .\.venv-graphify-py312\Scripts\python.exe tools/graphify/prepare_corpus.py
```

### Usar desde OpenCode

Abre OpenCode en la raíz del repositorio y ejecuta:

```text
/graphify
/graphify .graphify-corpus --update
/graphify query "¿Qué módulos participan en la carrera?"
```

El comando `.opencode/commands/graphify.md` carga la skill de
`.opencode/skills/graphify/SKILL.md`, que adapta el flujo upstream al modelo y
herramientas de OpenCode. **No necesitas Claude Code ni una cuenta de Anthropic**
para esta opción. La skill usa directamente el Python del entorno aislado, sin
necesidad de activarlo. Si no aparece el comando, utiliza `/reload`.

La primera ejecución prepara `.graphify-corpus/`: copias Markdown de los scripts,
el README y el proyecto Rojo, con su ruta de origen. Así los scripts Luau pueden
participar en la **extracción semántica**, aunque Graphify no tenga un parser AST
de Luau. No se modifica ningún archivo del juego. Tras eliminar o mover módulos,
haz una reconstrucción completa con `/graphify`, para evitar nodos obsoletos.

### Usar desde Claude Code

Prepara el mismo corpus, activa el entorno y abre Claude Code desde esa terminal:

```powershell
& .\.venv-graphify-py312\Scripts\python.exe tools/graphify/prepare_corpus.py
. .\.venv-graphify-py312\Scripts\Activate.ps1
claude
```

Dentro de Claude Code utiliza `/graphify .graphify-corpus` o
`/graphify .graphify-corpus --update`. Vuelve a preparar el corpus antes de actualizar.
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

Los resultados quedan en `graphify-out/` (HTML, JSON e informes) y se excluyen de
Git junto con el corpus, el entorno y la skill generada de Claude. Las definiciones
de OpenCode y los instaladores sí se versionan para compartir el entorno.
Graphify **no dispone de análisis AST nativo para Luau** en esta versión:
el grafo semántico ayuda con documentación y planificación, no sustituye las pruebas
del juego. La extracción semántica utiliza el proveedor del cliente elegido:
revisa los archivos que incluyas y el consumo de tu cuenta antes de ejecutarla.

## Estructura

| Carpeta | Va a | Para qué |
|---|---|---|
| `src/server` | ServerScriptService | Lógica del servidor (daño, puntos, guardado) |
| `src/client` | StarterPlayerScripts | Controles, cámara, interfaz |
| `src/shared` | ReplicatedStorage.Shared | Config y módulos comunes |

## Reglas

- **Código en el repo, mapas y builds en Team Create.** No editar scripts directamente en Studio.
- Trabaja en una rama (`feature/lo-que-sea`) y abre un pull request.
- Modelos de Blender (`.blend`, `.fbx`) van en la carpeta compartida, no en el repo.
- Escala: 1 stud ≈ 0,28 m.
