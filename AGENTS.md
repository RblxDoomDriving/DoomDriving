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
