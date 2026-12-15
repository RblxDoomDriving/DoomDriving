@AGENTS.md

## Claude Code

- Para features nuevas y bugs en `src/` usa la skill `tdd` (`/tdd`). Escribe el
  spec y verás el fallo antes de editar `src/`.
- `.claude/settings.json` pide confirmación al editar `src/`: antes de aprobarla
  comprueba que la salida roja de `lune run tests/unit` ya está en la conversación.
