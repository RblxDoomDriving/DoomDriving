# Comparación de bots de revisión de PRs

Investigación de DOO-15. Datos leídos de la documentación oficial de cada producto
el 10 de diciembre de 2026. Los precios y las funciones cambian: comprobar la
fuente antes de decidir con estos datos.

"No verificado" significa que no se encontró en la documentación oficial.

## Resumen

| Bot | Aprueba | Pide cambios | Re-review incremental | Reglas desde la rama base |
|---|---|---|---|---|
| CodeRabbit | Sí | Sí | Sí | No verificado |
| Greptile | Sí | No visto | No verificado | Sí |
| Qodo | Sí (beta) | No | Parcial | No verificado |
| GitHub Copilot | Sí | No | No | No: lee la rama del PR |
| Cursor Bugbot | No | No | Sí | Sí |
| Claude Code Review | No | No | Sí | Sí |

Solo CodeRabbit da los dos veredictos que pide el ticket.

## Detalle por bot

### CodeRabbit

- **Invocación:** automática en cada PR. `@coderabbitai review` hace una revisión
  incremental y `@coderabbitai full review` una completa.
- **Veredicto:** con `reviews.auto_approvals.enabled`, apagado por defecto, pide
  cambios ante hallazgos bloqueantes y aprueba cuando se cumplen los requisitos.
  `min_blocking_severity` fija el umbral en `major` o `critical`.
- **Commits nuevos:** revisa solo lo nuevo. Antes de aprobar comprueba que el HEAD no
  cambió.
- **Reglas:** `.coderabbit.yaml`.
- **Precio:** plan sin pago para repositorios públicos, con límites de frecuencia.
- **Fuentes:** <https://docs.coderabbit.ai/pr-reviews/automatic-approvals>,
  <https://docs.coderabbit.ai/guides/commands>,
  <https://docs.coderabbit.ai/management/plans>

### Greptile

- **Invocación:** automática, o comentando `@greptileai`.
- **Veredicto:** `autoApprove` aprueba solo con puntuación de confianza 5/5. No se
  vio que pida cambios.
- **Commits nuevos:** un push descarta su aprobación. `autoReview` elige qué eventos
  lanzan una revisión: `open`, `push`, `rebase`.
- **Reglas:** `.greptile/config.json` y `.greptile/rules.md`. La política de
  aprobación se lee de la rama base.
- **Hallazgos:** severidades P0, P1 y P2. `strictness` de 1 a 3 regula el ruido.
- **Precio:** plan gratis con 50 créditos al mes para un desarrollador; créditos
  gratis para proyectos de código abierto que califiquen.
- **Fuentes:** <https://www.greptile.com/docs/llms-full.txt>,
  <https://www.greptile.com/pricing>

### Qodo

- **Invocación:** automática, o comentando `/agentic_review`.
- **Veredicto:** los *workflows*, en beta, aprueban como `qodo-bot` o ponen una
  etiqueta cuando el PR cumple unas condiciones. No pide cambios.
- **Commits nuevos:** tacha los hallazgos resueltos. La etiqueta vale solo para el
  commit revisado.
- **Reglas:** `.pr_agent.toml`.
- **Hallazgos:** severidades High, Medium y Low.
- **Precio:** no verificado para repositorios públicos.
- **Fuentes:** <https://docs.qodo.ai/code-review/use-qodo-in-prs>,
  <https://docs.qodo.ai/governance/set-up-approval-workflows>

### GitHub Copilot code review

- **Invocación:** desde el menú *Reviewers* del PR. No hay comando por comentario.
- **Veredicto:** por defecto deja una review de tipo "Comment". Con las aprobaciones
  activadas puede aprobar. Siempre incluye una valoración de aprobación en el resumen.
- **Commits nuevos:** no vuelve a revisar salvo que se configure. Un push descarta su
  aprobación. Al re-revisar puede repetir comentarios ya resueltos.
- **Reglas:** `.github/copilot-instructions.md`,
  `.github/instructions/**/*.instructions.md` y `AGENTS.md`.
- **Hallazgos:** severidades High, Medium y Low.
- **Precio:** unos 0,25, 1,50 o 10 USD por revisión según el nivel de esfuerzo.
- **Fuente:**
  <https://docs.github.com/en/copilot/how-tos/use-copilot-agents/request-a-code-review/use-code-review>

### Cursor Bugbot

- **Invocación:** automática en cada actualización, o comentando `cursor review` o
  `bugbot run`.
- **Veredicto:** no aprueba ni pide cambios. Comenta y deja un *check* que queda en
  `neutral` aunque haya hallazgos, salvo que se configure para fallar.
- **Commits nuevos:** incremental por defecto.
- **Reglas:** `.cursor/BUGBOT.md`. La configuración se lee de la rama base.
- **Precio:** no verificado.
- **Fuente:** <https://cursor.com/docs/bugbot>, que redirige a
  <https://docs.grok.com/build/agents-window/bugbot>

### Claude Code Review

- **Invocación:** automática según el ajuste del repositorio, o comentando
  `@claude review`.
- **Veredicto:** no aprueba ni bloquea por sí solo. Comentarios en línea, resumen y
  un *check*.
- **Commits nuevos:** tras un push se centra en lo cambiado. Si el diff no cambió,
  conserva el resultado anterior.
- **Reglas:** `REVIEW.md` y `CLAUDE.md`, leídos de la rama base.
- **Hallazgos:** severidades Important, Nit y Pre-existing. Tiene una etapa que
  verifica los hallazgos antes de publicarlos.
- **Disponibilidad:** solo planes Team y Enterprise. No deja elegir el modelo.
- **Fuente:** <https://code.claude.com/docs/en/code-review>

## Ideas que copiamos

1. **Dos modos**: revisión incremental por defecto y revisión completa a petición
   (CodeRabbit).
2. **Umbral de severidad** para pedir cambios; lo menor queda como aviso (CodeRabbit).
3. **Comprobar el HEAD justo antes de aprobar**, y dar por caducada la aprobación al
   llegar un commit nuevo (CodeRabbit, Copilot, Greptile).
4. **Leer las reglas de la rama base**, nunca del PR (Bugbot, Greptile, Claude).
5. **Verificar los hallazgos antes de publicar**, con tope de sugerencias menores y
   una categoría aparte para lo que ya existía (Claude, Qodo).
6. **No hacer nada si el diff no cambió** desde la última revisión (Claude, Bugbot).

## Ideas que descartamos

- **Revisión automática en cada push.** El ticket pide que se lance a mano, y cada
  revisión gasta créditos.
- **Aprobación sin persona responsable.** Aquí la aprobación sale con la cuenta de
  quien lanza el reviewer.
- **Aprender reglas solo a partir de los PRs** (Bugbot, CodeRabbit, Greptile). Las
  reglas viven en `lista-roblox.md` y se cambian con un PR.

## Con qué se paga el nuestro

| Vía | Requisito | Se descuenta de |
|---|---|---|
| `claude -p` con la sesión iniciada | Cualquier plan de Claude | Los límites del plan |
| `claude -p` con `ANTHROPIC_API_KEY` | Plan Max, Ultra o Team con los créditos reclamados | Los créditos mensuales de API |

Los créditos de API solo cubren ejecuciones lanzadas desde una terminal. Lanzado
desde la app de escritorio, una extensión del IDE o GitHub Actions cuenta como uso
de Claude Code.

Fuente:
<https://support.claude.com/en/articles/17154008-monthly-api-credits-for-max-ultra-and-team-plans>

## Otros candidatos

Encontrados el 10 de diciembre de 2026 en una comparativa publicada por cubic, que
vende uno de ellos. **Sin verificar todavía en la documentación de cada producto**,
tampoco si aprueban o piden cambios.

| Bot | Gratis en repositorio público | Nota |
|---|---|---|
| cubic | Sí, sin solicitud | Solo GitHub. Tiene aprobación automática, no incluida en su plan gratis de repos privados |
| Sourcery | Sí, sin solicitud | GitHub y GitLab |
| Kodus (Kody) | Edición comunitaria | Hay que poner una API key propia de un modelo |
| PR-Agent | Código abierto (MIT) | Lo ejecutas tú con tu API key; admite modelos de Anthropic |
| Macroscope | 100 USD de uso inicial | Después cobra por tamaño del diff |
| Graphite | Plan Hobby limitado | Solo repos de cuentas personales |

Dos datos de la misma fuente que afectan a CodeRabbit: en repositorios públicos con
menos de 10 estrellas hay que pedir cada revisión con `@coderabbitai review`, y el
número de revisiones por hora depende de las estrellas.

### Comparativa independiente

Martian publica *Code Review Bench* (<https://codereview.withmartian.com/>), que
puntúa bots sobre PRs reales de código abierto con F1: cuántos fallos reales
encuentran frente a cuántos comentarios suyos son erróneos. Según la cita de cubic
(octubre de 2026): cubic 64,0 %, Kody 63,4 %, Greptile 63,2 %, CodeRabbit 61,8 %,
Claude 60,9 %. La tabla cambia a diario y no la hemos leído directamente. No mide
código de Roblox.

Fuente: <https://www.cubic.dev/blog/free-ai-code-review-tools>

## Recomendación: qué instalar para probar

Pedimos a un administrador de la organización que instale estos bots en
`DoomDriving`, solo para la prueba. Ninguno cuesta dinero en un repositorio público,
salvo el uso de la API en los dos últimos.

| Bot | Por qué | Usa nuestra API de Claude |
|---|---|---|
| CodeRabbit | Es el único con documentación verificada de que aprueba y pide cambios | No: usa sus propios modelos |
| cubic | Primero en la comparativa de Martian; tiene aprobación automática | No |
| Sourcery | Gratis sin solicitud; sirve de tercer punto de comparación | No |
| PR-Agent | Código abierto; se le pone el modelo que queramos, también Opus | Sí |
| Kodus (Kody) | Segundo en la comparativa de Martian; edición comunitaria | Sí |

Los tres primeros son apps de GitHub: se instalan en dos minutos y no necesitan
ninguna clave. PR-Agent y Kodus necesitan una API key de Anthropic.

### Con la API de Claude

- La clave sale del workspace "Doom Driving" de la Console, con límite de gasto y
  una clave distinta de las de los reviewers humanos, para poder revocarla sola.
- Se guarda como *secret* del repositorio (`ANTHROPIC_API_KEY`). Nunca en un
  archivo, en un comentario ni en Linear. Crear el secret requiere un administrador.
- En PRs que vienen de un fork GitHub no entrega los secrets, así que ahí estos dos
  bots no funcionan. Hoy todos los PRs salen de ramas del propio repo.
- **Por confirmar antes de instalar:** que el uso desde un bot en GitHub Actions se
  descuente de los créditos mensuales del plan y no se cobre aparte. La ayuda de
  Anthropic dice que los créditos no cubren ejecuciones de Claude Code lanzadas
  desde GitHub Actions; no aclara el caso de otra herramienta con la misma clave.
- **Por verificar al instalar:** que PR-Agent y Kodus aprueban y piden cambios, y
  los nombres exactos de su configuración.

### Cómo se compara

1. Se eligen dos o tres PRs abiertos y cada bot los revisa.
2. Nuestro comando revisa los mismos con `--simular`.
3. Una persona marca cada hallazgo como real o falso.
4. Se anota por bot: hallazgos reales, falsos, veredicto y coste.

En repositorios públicos con menos de 10 estrellas CodeRabbit no revisa solo: hay
que comentar `@coderabbitai review` en cada PR.

Al terminar se desinstalan los que no se vayan a usar.
