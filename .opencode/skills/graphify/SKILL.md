---
name: Graphify
description: Generar, actualizar o consultar grafos de conocimiento del repositorio Roblox usando Graphify desde OpenCode, incluyendo Luau mediante un corpus Markdown.
---

# Graphify para OpenCode

Esta es una adaptación local de https://github.com/Graphify-Labs/graphify,
no una integración oficial de Graphify ni un panel de Roblox.

## Entorno

Trabaja desde la raíz del repositorio. Comprueba que existe
`.venv-graphify-py312/Scripts/python.exe` y que puede importar `graphify`.
Si no existe, pide ejecutar `tools/graphify/setup.ps1`. No instales paquetes
globalmente ni cambies configuraciones del usuario o hooks de Git.

Usa el Python del entorno aislado para **todos** los comandos, aunque el documento
upstream diga `python`, `python3` o `pip`. En PowerShell:

```powershell
& .\.venv-graphify-py312\Scripts\python.exe -c "import graphify"
```

## Flujo

1. Lee `README.md`, sección Graphify, y las instrucciones upstream instaladas en
   `.venv-graphify-py312/Lib/site-packages/graphify/skill.md`.
2. Para generar o actualizar el grafo del juego, prepara primero el corpus:
   `& .\.venv-graphify-py312\Scripts\python.exe tools/graphify/prepare_corpus.py`.
   Usa `.graphify-corpus` como entrada por defecto. Para consultas de un grafo
   existente no hace falta regenerar el corpus.
3. Sigue las fases upstream de detección, extracción, combinación, construcción,
   comunidades e informes, con las adaptaciones siguientes.
4. Guarda resultados en `graphify-out/` en la raíz del proyecto. Nunca escribas
   en `src/` ni incluyas entornos virtuales, credenciales o artefactos Roblox.
5. Informa de la cobertura, archivos omitidos y limitaciones. No afirmes que un
   grafo garantiza compatibilidad o que se han ejecutado pruebas de Roblox.

## Adaptaciones obligatorias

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
  leyendo `graphify-out/graph.json` con las funciones Python upstream.
