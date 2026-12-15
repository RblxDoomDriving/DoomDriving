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
3. Comprueba que las políticas de Actions permitan `actions/github-script`,
   acciones Docker de Docker Hub y `pull-requests: write` para `GITHUB_TOKEN`.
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
- Antes de invocar Claude se consulta la API para comprobar permisos,
  aprobación no retirada/reemplazada y SHA todavía vigente.
- Cada nueva aprobación válida puede generar otra ejecución y coste.
  La concurrencia cancela ejecuciones anteriores del mismo PR, pero no garantiza
  que se eviten llamadas ya facturadas.
- No se hace checkout ni se ejecutan scripts del PR. La configuración está en
  el workflow; se deshabilita la carga de `.pr_agent.toml` local/global.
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

## Versiones y pruebas

Se usa la imagen oficial `pragent/pr-agent:0.51.0-github_action`, fijada por el
digest multi-arquitectura
`sha256:94c7134dc1d6addde4e3d62738d6076996e3cf0ef561fc5e15eb72d46667e2dd`.
Al actualizarla, verifica el digest del nuevo release y vuelve a probar:

```sh
node --test .github/scripts/*.test.cjs
```

Estas pruebas locales ejecutan la validación de aprobación con una API simulada
y comprueban la configuración del workflow. No invocan Anthropic ni prueban
publicación real en GitHub. La prueba completa requiere el secreto, la variable
del modelo y la aprobación humana del PR de ejemplo.

Referencias: [PR-Agent](https://github.com/The-PR-Agent/pr-agent),
[seguridad y pinning](https://github.com/The-PR-Agent/pr-agent/blob/v0.51.0/SECURITY.md).
