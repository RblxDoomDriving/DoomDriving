# Graphify: política común para agentes

Aplica este flujo a agentes principales y subagentes, independientemente del modelo.

- Antes de investigar arquitectura, dependencias o el impacto de un cambio, consulta
  `.graphify/output/GRAPH_REPORT.md` y las relaciones relevantes de
  `.graphify/output/graph.json`, si existen. No cargues el grafo entero si basta
  una búsqueda dirigida. Para tareas ajenas al código no es necesario consultarlo.
- El grafo es orientación, no la fuente de verdad. Comprueba las rutas y líneas en
  los originales antes de editar o afirmar un comportamiento. Puede estar obsoleto.
  Los scripts Luau se analizan semánticamente, no mediante un AST nativo.
- Si falta el grafo, indícalo y continúa leyendo las fuentes. No bloquees la tarea,
  no inventes relaciones ni generes un grafo automáticamente.
- Para generar, actualizar o realizar consultas avanzadas, carga la skill Graphify
  del cliente. En OpenCode: `.opencode/skills/graphify/SKILL.md` y `/graphify`.
  Usa exclusivamente `.graphify/.venv/Scripts/python.exe`; comprueba que puede
  importar Graphify. Si falta, pide ejecutar `.graphify/tools/setup.ps1`.
- Edita los originales, nunca el corpus. Al terminar cambios en `src/`, README o
  `default.project.json`, avisa de que el grafo puede requerir actualización.
  Una actualización requiere grafo y manifiesto existentes; mover o eliminar
  fuentes requiere reconstrucción completa. No regeneres por cada edición.
- La extracción semántica consume tokens: ejecútala solo por petición del usuario
  y pide confirmación del tamaño/coste antes de procesar corpus grandes. No
  invoques otros clientes de IA ni servicios adicionales sin autorización.
- Respeta los permisos del agente: Plan y agentes de lectura solo consultan.
  Al delegar, incluye esta política y las rutas originales relevantes si el cliente
  no propaga instrucciones. No habilites herramientas ni cambies modelos o permisos.
- Solo un agente coordinador debe escribir corpus/grafo en un mismo worktree.
  Los subagentes pueden devolver fragmentos separados por encargo; no deben lanzar
  generaciones concurrentes sobre `.graphify/output/`.
- Conserva resultados en `.graphify/output/`, corpus en `.graphify/corpus/` y
  temporales en `.graphify/output/work/`. No actives hooks upstream ni watchers,
  ni instales MCP o hooks de Git. Las consultas no requieren regenerar el corpus.
- Distingue relaciones explícitas (EXTRACTED), inferencias (INFERRED) y dudas
  (AMBIGUOUS). El grafo no sustituye TDD, CI ni pruebas en Roblox Studio.
