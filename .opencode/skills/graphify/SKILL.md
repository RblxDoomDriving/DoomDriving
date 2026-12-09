---
name: Graphify
description: Generar, actualizar o consultar grafos de conocimiento del repositorio Roblox usando Graphify desde OpenCode, incluyendo Luau mediante un corpus Markdown.
---

# Graphify para OpenCode

Esta es una adaptación local de https://github.com/Graphify-Labs/graphify,
no una integración oficial de Graphify ni un panel de Roblox.

## Entorno

Trabaja desde la raíz del repositorio. Comprueba que existe
`.graphify/.venv/Scripts/python.exe` y que puede importar `graphify`.
Si no existe, pide ejecutar `.graphify/tools/setup.ps1`. No instales paquetes
globalmente ni cambies configuraciones del usuario o hooks de Git.

Usa el Python del entorno aislado para **todos** los comandos, aunque el documento
upstream diga `python`, `python3` o `pip`. En PowerShell:

```powershell
& .\.graphify\.venv\Scripts\python.exe -c "import graphify"
```

## Flujo

Aplica primero `.graphify/tools/agent-policy.md`, compartida por todos los
agentes. El plugin `.opencode/plugins/graphify/` la incorpora en el contexto;
no ejecuta extracción ni actualizaciones automáticamente.

1. Lee `README.md`, sección Graphify, y las instrucciones upstream instaladas en
   `.graphify/output/upstream-skill.md` (copia adaptada por el instalador).
   Si falta, lee `.graphify/.venv/Lib/site-packages/graphify/skill.md` y aplica
   las sustituciones de rutas descritas abajo antes de ejecutar ejemplos.
2. Para generar o actualizar el grafo del juego, prepara primero el corpus:
   `& .\.graphify\.venv\Scripts\python.exe .graphify/tools/prepare_corpus.py`.
   Usa `.graphify/corpus` como entrada por defecto. Para consultas de un grafo
   existente no hace falta regenerar el corpus.
3. Sigue las fases upstream de detección, extracción, combinación, construcción,
   comunidades e informes, con las adaptaciones siguientes.
4. Guarda resultados en `.graphify/output/` y temporales en
   `.graphify/output/work/`. Nunca escribas
   en `src/` ni incluyas entornos virtuales, credenciales o artefactos Roblox.
5. Informa de la cobertura, archivos omitidos y limitaciones. No afirmes que un
   grafo garantiza compatibilidad o que se han ejecutado pruebas de Roblox.

## Adaptaciones obligatorias

- Todas las rutas aquí indicadas son relativas a la raíz del repositorio, no al
  directorio de esta skill. No ejecutes dos generaciones simultáneas sobre la misma
   salida. Las definiciones de descubrimiento de OpenCode y `AGENTS.md` son
   adaptadores; la política y la lógica común permanecen en `.graphify/tools/`.
- Sustituye `graphify-out/` de upstream por `.graphify/output/`, y sus temporales
  `.graphify_*` por `.graphify/output/work/.graphify_*`. Crea `work/` antes de usarlos.
  No cambies el directorio de trabajo: `source_file` sigue relativo al repositorio.
- La caché upstream tiene una ruta fija. Usa las funciones de `local_cache` en
  lugar de `graphify.cache`: añade `sys.path.insert(0, '.graphify/tools')` antes
  de importarlas. No modifiques los paquetes instalados para cambiar rutas.
- En `save_manifest`, `load_manifest` y `detect_incremental` pasa explícitamente
  `manifest_path='.graphify/output/manifest.json'`. En exportación, consultas,
  benchmark e ingestión pasa siempre la ruta completa de salida adaptada.
- Los resultados de consultas se guardan en `.graphify/output/memory/`.
  No se incorporan automáticamente al corpus exportado. No actives `--watch` ni
  hooks: sus rutas upstream no respetan esta organización.
- Tras migrar rutas, prepara otra vez el corpus antes de actualizar. Un grafo
  conservado es consultable pero puede contener documentación anterior; una
  reconstrucción completa renueva las referencias. No reescribas citas históricas.

- La extracción semántica utiliza el modelo activo de OpenCode: no requiere
  Claude Code ni una cuenta de Anthropic. Sí necesita un proveedor/modelo
  configurado en OpenCode y puede consumir tokens.
- Donde upstream diga Claude, interpreta el agente/modelo activo. Donde diga
  `Agent`, usa el mecanismo de subagentes disponible en OpenCode; esta skill
  autoriza delegar la extracción por lotes si está disponible. No supongas que
  existe una herramienta llamada literalmente `Agent`. Si no hay delegación,
  procesa lotes de forma secuencial y comunica esa limitación.
- Los archivos Luau exportados son **documentos**, no código con AST reconocido.
  Inclúyelos en extracción semántica. Conserva en cada nodo/relación la ruta
  original que figura en `source_file` del frontmatter y cita líneas del archivo
  original cuando las hayas comprobado. No inventes soporte AST para Luau.
- Si no hay archivos AST, inicializa el fragmento AST vacío. Si no hay extracción
  semántica, inicializa su fragmento vacío antes de combinar; no leas archivos
  temporales inexistentes.
- Antes de procesar un corpus grande, comunica tamaño y coste estimado y pide
  confirmación. Nunca invoques otro CLI de IA ni un servicio externo adicional
  sin autorización.
- EXTRACTED solo para relaciones explícitas; marca deducciones INFERRED y dudas
  AMBIGUOUS. No utilices inferencias como resultados de pruebas.
- En `--update`, sigue el flujo incremental upstream solo si el grafo y su
  manifiesto existen. Si no, realiza una generación completa. Si desaparecen
  fuentes o cambia la estructura del grafo, prefiere una reconstrucción completa:
  la combinación incremental upstream puede conservar nodos obsoletos.
- No instales el MCP ni hooks automáticamente. Las consultas pueden ejecutarse
  leyendo `.graphify/output/graph.json` con las funciones Python upstream.
