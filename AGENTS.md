# Instrucciones compartidas del repositorio

## Graphify

Lee y aplica `.graphify/tools/agent-policy.md` antes de investigar arquitectura,
dependencias o impacto de cambios. Es la única política de Graphify para todos
los agentes y clientes; no copies sus reglas en cada definición de agente.

OpenCode incorpora esa política automáticamente mediante
`.opencode/plugins/graphify/`. En clientes que lean `AGENTS.md`, sigue la misma
política desde aquí. Si delegas a un agente que no hereda estas instrucciones,
incluye la ruta de la política en el encargo.

La configuración específica para generar o consultar con OpenCode está en
`.opencode/skills/graphify/SKILL.md`. Graphify no sustituye la verificación de las
fuentes ni las pruebas del proyecto.

## TDD en features nuevas

Toda feature nueva o cambio de comportamiento en `src/` sigue rojo → verde →
refactor, sin excepciones y sin depender de hooks. Procedimiento completo en
`.agents/skills/tdd/SKILL.md`; comandos y plantilla de spec en `tests/README.md`.

1. **Rojo**: escribe primero `tests/specs/Nombre.spec.luau` y ejecuta
   `lune run tests/unit`. Debe fallar por el comportamiento que falta, no por un
   error de importación o sintaxis. No toques `src/` en esta fase.
2. **Verde**: implementa lo mínimo en `src/` y vuelve a ejecutar hasta que pase.
3. **Refactor**: limpia sin cambiar comportamiento, con las pruebas en verde, y
   ejecuta `stylua --check src tests` y `selene src tests`.
4. **Evidencia**: en tu respuesta final pega la salida del fallo (rojo) y la del
   paso a verde. Sin esa evidencia la feature no se da por terminada.

Si algo no es probable con TestEZ (servicios reales, física, red), dilo de forma
explícita y deja una nota de prueba manual en Studio en lugar de omitir el paso.
Corregir un bug también empieza por una prueba que lo reproduzca.

## Ramas

El nombre de la rama es **únicamente el ID del ticket**, tal cual (por ejemplo
`DOO-14`), sin prefijo, sin descripción y sin sufijos.

- Usa el ID que te dé el usuario o el que figure en el ticket. No lo deduzcas ni
  lo inventes a partir de la tarea, de otras ramas o de commits previos.
- Si no tienes un ID de ticket, **pregunta y espera**; no crees la rama con otro
  nombre ni con uno provisional.
- Crea la rama desde `main` actualizado: `git switch -c DOO-14 main`.
- Los commits empiezan por el mismo ID: `DOO-14: descripción corta`.
- No renombres ni reutilices ramas de otros tickets.

## Pull requests creados por IA

Esta regla se aplica a cualquier IA que cree o actualice un PR del repositorio.

- La descripción debe ser concisa: un resumen breve de lo que contiene la tarea
  y el estado de las pruebas (pasaron, fallaron o no se ejecutaron).
- No pegues logs ni salidas completas de comandos en el PR. La evidencia TDD
  exigida arriba se conserva en la conversación, no en la descripción del PR.
- No añadas sugerencias de mantenimiento como recargar Graphify ni avisos
  secundarios sobre problemas preexistentes ajenos al cambio, como finales CRLF.
- Menciona solo los fallos o bloqueos que afecten al cambio y las condiciones
  de aceptación que sigan pendientes. No presentes CI pendiente como aprobado.
