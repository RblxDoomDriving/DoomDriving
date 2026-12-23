# Pruebas de DoomDriving

## Comandos

Desde la raíz, con las versiones de `rokit.toml`:

```sh
rojo build default.project.json --output DoomDriving.rbxlx
lune run tests/integration
lune run tests/modules
lune run tests/unit
lune run tests/runner-checks
node --test .github/scripts/approval-policy.test.cjs
```

Node solo es necesario para comprobar la política del workflow, no para las suites
Luau. GitHub proporciona Node en el runner Ubuntu.

`tests/unit.luau` construye `tests/unit.project.json` y guarda el lugar desechable
en `tests/.generated/unit.rbxlx`, ignorado por Git. La lógica bajo prueba sale de
`src/`, no de una copia mantenida manualmente. El adaptador ejecuta ModuleScripts
deserializados con `script`, `require` y caché de módulos. Solo TestEZ recibe un
reloj para sus métricas y un adaptador de salida de `TestService`.
Los módulos reciben también `Enum` de `@lune/roblox` para cargar los controles de
`Config`; esto no simula servicios ni entrada del jugador.

No se implementa el motor Roblox ni se ofrece un sandbox para código no confiable.
Las pruebas que necesiten servicios reales, eventos físicos o red deben ejecutarse
en Studio mediante una integración distinta.

## Añadir una prueba (rojo → verde → refactorización)

1. Crea un archivo `tests/specs/Nombre.spec.luau`.
2. Para un módulo puro nuevo, añade su ruta a `ServerStorage.Source` en
   `tests/unit.project.json`; no lo dupliques.
3. Escribe primero el comportamiento que falta:

   ```lua
   local module = require(script.Parent.Parent.Source.Nombre)

   -- selene: allow(undefined_variable)
   return function()
       describe("Nombre", function()
           it("describe un resultado observable", function()
               expect(module.operation()).to.equal("esperado")
           end)
       end)
   end
   ```

4. Ejecuta `lune run tests/unit` y comprueba que el nuevo caso falla por el
   comportamiento que falta, no por un error de importación.
5. Implementa lo mínimo para que pase y después refactoriza.
6. Comprueba formato y análisis con `stylua --check src tests` y `selene src tests`.

Las funciones globales BDD son inyectadas por TestEZ. La anotación Selene se limita
al bloque de especificación; los archivos externos de `vendor/` quedan excluidos
del formato y análisis para conservarlos sin modificaciones.

El runner devuelve error ante fallos, errores de planificación, cero tests, tests
omitidos y modificadores de foco/omisión (`fit`, `xit`, etc.). No se admiten suites
parcialmente ejecutadas como un CI correcto.

`runner-checks.luau` ejecuta el runner como proceso hijo: exige éxito para la suite
real y códigos de error para los fixtures negativos. No modifica archivos de
producción ni las especificaciones; los fixtures se crean solo en el modelo
deserializado en memoria.

## Escena de prueba

Un lugar aparte para probar obstáculos sin esperar al resto del juego: un tramo recto, un jugador de mentira que
avanza solo a la velocidad de `Config` y los obstáculos del módulo real (`src/server/Obstacles.luau`).

```sh
rojo build tests/scene.project.json --output Escena.rbxlx
```

Abre `Escena.rbxlx` en Studio y dale a Play. En el panel de la izquierda:

| Botón | Qué hace |
|---|---|
| Mi carril ◀ ▶ | Cambia de carril al jugador; en los bordes se queda donde está |
| Poner Car / Truck 1 2 3 | Pone el obstáculo en ese carril, 150 studs por delante |
| Cruza Pedestrian / Dog / Cow / Ball ◀ ▶ | Lo hace cruzar hacia ese lado, 220 studs por delante: primero avisa con un «!». Si no cabe antes del final, sale al principio del tramo |
| Pausa | Para y reanuda al jugador, para mirar con calma; los cruces siguen |
| Quitar todo | Deja el tramo vacío |
| Reiniciar | Vuelve al inicio con los obstáculos de `Layout` |

Cuando el jugador toca un obstáculo, el coche se pone amarillo, sube la cuenta de choques y en Output sale
`[Escena] Choque con …`. Al acabar el tramo vuelve al inicio y cada vuelta va más rápido.

Para una prueba que quieras repetir, cambia la lista `obstacles` de `tests/scene/Layout.luau` (tipo, carril y
`z`) y vuelve a construir. Si `Obstacles` aprende un tipo nuevo, añádelo a `KINDS` y tendrá sus botones; su
largo va también en `LENGTHS`, en `tests/specs/Scene.spec.luau`. Si cruza la carretera, va en `CROSSERS`.

La escena simplifica a propósito dos cosas que son de otros módulos: el cambio de carril es instantáneo y el choque
es un contacto de cajas para verlo en pantalla, no la detección del juego. Nada de `tests/scene/` llega al juego
publicado. La suite `Scene` comprueba el avance del jugador y que la lista de `Layout` sea válida; el panel, la
cámara y los choques se prueban en Studio.

## Qué se ejecuta en CI

- `ci.yml`: formato, Selene, build de producción, integración y contratos de los
  seis módulos vacíos en push/PR.
- `testez-approved.yml`: comprobación del runner y suite TestEZ tras aprobación.
- El runner manual sigue disponible en local para el ciclo TDD antes de pedir
  revisión; la restricción de aprobación afecta a la ejecución automática en Actions.

El workflow descarga el SHA aprobado y valida la revisión con la API antes y después
de las pruebas. Las reglas de protección de rama del README son indispensables
para bloquear el merge e invalidar aprobaciones tras cambios.

Las pruebas y TestEZ solo se montan en el proyecto de tests. No se añaden a
`default.project.json` ni al lugar publicado.

`tests/modules.luau` no usa TestEZ: comprueba los seis esqueletos en el build de
producción, su tabla pública con `init`, `start` y `destroy`, y llamadas repetidas
a esas funciones vacías. No ejecuta las implementaciones actuales de `Drive`,
`Phone`, `Track` o `Race`, ni valida física, UI o persistencia.
