# Revisión con PR-Agent y Claude

El workflow `.github/workflows/pr-agent.yml` ejecuta `/review` después de una
aprobación humana, antes del merge. Publica una revisión en español como
`github-actions[bot]`; no modifica código ni aprueba o fusiona el PR.

## Activación (administrador del repositorio)

En **Settings → Secrets and variables → Actions**:

1. En **Secrets**, crea `ANTHROPIC_KEY` con una API key de Anthropic con saldo.
   No la incluyas en archivos, comentarios, capturas o mensajes.
2. En **Variables**, crea `PR_AGENT_MODEL` con el identificador LiteLLM completo
   del modelo Claude habilitado en tu cuenta, con formato `anthropic/claude-...`.
   Por ejemplo, `anthropic/claude-sonnet-4-5-20250929`, si tu cuenta aún lo ofrece.
   Elige el modelo en la consola de Anthropic; no hay un modelo predeterminado
   ni fallback hacia OpenAI u otro proveedor.
3. Comprueba que las políticas de Actions permitan `actions/checkout`,
   `actions/github-script`, `actions/upload-artifact`, acciones Docker de Docker
   Hub y `pull-requests: write` para `GITHUB_TOKEN`. El runner necesita acceso
   a GitHub Releases para descargar Gitleaks.
   El token de GitHub lo proporciona Actions: no hace falta crear un PAT.
4. Integra este PR. Para probarlo, abre un PR interno de ejemplo y pide a
   **otro colaborador con permiso de escritura** que apruebe el commit más reciente.
5. Revisa **Actions → PR-Agent tras aprobación** y el comentario del bot.
   Si faltan la clave o el modelo, el job falla con una indicación sin mostrar
   sus valores. Si Anthropic rechaza el modelo o la clave, revisa los logs.

La cuenta que crea un PR no puede aprobarlo. Una aprobación antigua no dispara
retroactivamente el workflow: hace falta enviar una nueva aprobación.

## Condiciones y seguridad

- Solo PR del propio repositorio, abiertos y no borradores; nunca forks.
- Solo eventos `pull_request_review: submitted` con estado `approved` y autor
  humano. No se ejecuta por apertura, push, merge o comentarios `/review`.
- Antes del checkout se consulta la API para comprobar permisos, aprobación no
  retirada/reemplazada y SHA todavía vigente. Se repite la validación antes de
  invocar Claude, exigiendo también que la base del PR no haya cambiado.
- Cada nueva aprobación válida puede generar otra ejecución y coste.
  La concurrencia cancela ejecuciones anteriores del mismo PR, pero no garantiza
  que se eviten llamadas ya facturadas.
- **Prepare**: checkout v7 por SHA, historial completo (`fetch-depth: 0`), sin
  credenciales persistentes, submódulos ni LFS. Este job usa token de solo lectura
  y no recibe `ANTHROPIC_KEY`. Solo ejecuta herramientas fijadas por el workflow,
  nunca scripts, tests o configuración procedentes del repositorio descargado.
- **Review**: runner separado sin checkout. Solo recibe la API key después de que
  prepare termine correctamente. Se deshabilita `.pr_agent.toml` local/global.
- PR-Agent recibe `contents: read` y `pull-requests: write`. Las etiquetas
  automáticas están deshabilitadas para no necesitar `issues: write`.
- El código/diff y contexto del PR se envían a **Anthropic** para la revisión.
  No incluyas secretos en el código y revisa las condiciones de privacidad del
  proveedor. El texto del PR sigue siendo entrada no confiable para un LLM.
- Los workflows también forman parte de los cambios revisados: inspecciona
  cuidadosamente cualquier modificación de Actions antes de aprobarla.
- No se cambia la protección de ramas. Este análisis es informativo, no una
  aprobación obligatoria, y no impide el merge. Una modificación/retirada de la
  aprobación o un push **durante** la llamada a Claude no se bloquea de forma
  atómica: la comprobación previa no equivale a fijar el PR inmutable.
- No reemplaza CI, TestEZ, TDD ni pruebas manuales en Roblox Studio.

## Escaneo CRÍTICO antes de enviar código a Claude

Gitleaks **8.30.1**, descargado del release oficial y verificado por SHA256,
inspecciona los cambios de **todos los commits entre merge base y SHA aprobado**
y sus mensajes. Detecta también una credencial añadida y eliminada en commits
distintos, aunque ya no aparezca en el diff final.

El escaneo no usa las exclusiones del revisor: también analiza cambios en código
generado/vendor. Se fuerza una configuración de confianza con las reglas
predeterminadas; el PR no puede desactivar el control con `.gitleaks.toml`,
`.gitleaksignore` o comentarios `gitleaks:allow`.

- **Hallazgo**: falla el job con clasificación CRÍTICO, se omite Claude y se
  avisa en el PR sin publicar el valor de ninguna coincidencia.
- **Error de descarga, checksum, Git o escáner**: también bloquea la revisión;
  no se interpreta un análisis incompleto como ausencia de secretos.
- Las coincidencias y logs brutos quedan solo en el runner desechable, con
  redacción activa. Nunca se imprimen ni se incluyen en los artefactos.
- Si se detecta una credencial, revócala/rótala y elimina su exposición del
  historial. Borrarla únicamente en un commit posterior no basta. Diagnostica
  localmente con Gitleaks, sin compartir los resultados sin revisar.

No es una garantía absoluta: las reglas pueden tener falsos positivos/negativos.
No se inspecciona todo el historial anterior al merge base ni contenido externo
como LFS/submódulos. Este control se ejecuta **después de la aprobación**, no evita
que un secreto llegue a GitHub con el push. Para prevenir ese primer push, activa
Secret Protection/secret scanning y push protection si tu plan lo permite, y/o
un escaneo local. No se han cambiado rulesets ni ajustes del repositorio.

## Revisión completa y criterios Luau

Se calcula `git merge-base` con los SHA validados y un `git diff` local completo,
sin ejecutar `textconv` ni filtros externos. Se excluyen `DoomDriving.rbxlx`,
`tests/.generated/**`, `tests/vendor/**`, `.graphify/output/**` y
`.graphify/corpus/**`. El patch es temporal: no se imprime ni se conserva.

**Adaptación respecto a Claude Code Action:** PR-Agent obtiene su propio diff
completo mediante la API de GitHub; no sustituye ese diff por el archivo local.
Se configuran las mismas exclusiones en `IGNORE.GLOB`. No se usa `gh pr diff`,
`/review -i`, revisión por commit ni la última revisión del bot como base.
El modo incremental queda expresamente deshabilitado; abarata repetición pero
puede ocultar interacciones. Los límites de contexto y del proveedor pueden
recortar archivos: el revisor debe reconocer esa cobertura limitada.

El prompt exige hallazgos accionables con gravedad y ubicación, y revisa:

- Luau estricto, tipos opcionales/narrowing, nil, tablas y `require` cíclicos.
- Autoridad del servidor, RemoteEvents, ownership, NaN/infinito y rate limiting.
- Limpieza de conexiones/Instances/tareas al salir o reaparecer, y ciclos de vida.
- Rendimiento móvil, ViewportFrames/escenas del feed y separación de gestos.
- Contratos reales en `docs/contratos.md`, `Config` y constantes por lado.
- Evidencia TDD y cobertura TestEZ/Lune sin afirmar ejecución ni simular Studio.
- Credenciales como CRÍTICO, sin repetir su valor en la revisión.

El contexto explícito se lee de la rama predeterminada: `AGENTS.md`,
`docs/contratos.md`, `tests/README.md`, `src/shared/Config.luau` y
`default.project.json`. El revisor no debe confundir módulos todavía vacíos o
contratos futuros con funcionalidades ya implementadas.

## Artefacto y revisión incompleta

El job **audit** intenta ejecutarse incluso si prepare/review fallan. Conserva
durante **7 días** un artefacto `pr-agent-execution-output-<run>-<attempt>`, que
contiene `pr-agent-execution-output.json` con:

- Enlace y número de ejecución/intento, PR y fecha.
- SHA aprobado, base, merge base, modelo y versiones de las herramientas.
- Resultado de preparación, escáner y revisión.

Es un **resumen seguro**, no la traza turno a turno de Claude Code. PR-Agent no
genera `claude-execution-output.json` ni expone por esta Action métricas de
subagentes; no se inventan esos datos. `token_counts` queda `null` y el resumen
indica que no hay traza disponible. No contiene prompts, respuestas, código,
mensajes de commit ni logs brutos, que podrían contener credenciales.

Si una aprobación validada termina en fallo de preparación o revisión, se publica
un comentario con el enlace a la ejecución antes de reintentar. **No se usa
`continue-on-error`**: el fallo original sigue rojo. Una cancelación global,
timeout o indisponibilidad de GitHub puede impedir el aviso o la subida del
artefacto; no hay garantía de conservar datos si el runner no llega a audit.

## Versiones y pruebas

Se usa la imagen oficial `pragent/pr-agent:0.51.0-github_action`, fijada por el
digest multi-arquitectura
`sha256:94c7134dc1d6addde4e3d62738d6076996e3cf0ef561fc5e15eb72d46667e2dd`.
Al actualizarla, verifica el digest del nuevo release y vuelve a probar:

```sh
node --test .github/scripts/*.test.cjs
```

Estas pruebas locales ejecutan las validaciones y notificaciones con una API
simulada y comprueban aislamiento, escaneo y configuración del workflow. No
invocan Anthropic ni prueban publicación real en GitHub. La prueba completa
requiere el secreto, la variable del modelo y la aprobación humana del PR de
ejemplo. Usa solo credenciales sintéticas para probar detecciones.

Referencias: [PR-Agent](https://github.com/The-PR-Agent/pr-agent),
[seguridad y pinning](https://github.com/The-PR-Agent/pr-agent/blob/v0.51.0/SECURITY.md).
