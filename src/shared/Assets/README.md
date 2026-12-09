# Assets compartidos

Esta carpeta se sincroniza mediante Rojo con `ReplicatedStorage.Shared.Assets`.
Su contenido es accesible tanto para el servidor como para los clientes.

## Qué incluir

- Recursos reutilizables representables con los formatos que admite Rojo, como
  archivos `.model.json` o definiciones de instancias con `init.meta.json`.
- Subcarpetas por finalidad cuando haya recursos que agrupar, por ejemplo `UI`
  o `Effects`; no es necesario crearlas vacías.
- Referencias a imágenes, sonidos o mallas publicadas en Roblox mediante sus
  identificadores, dentro de las propiedades de las instancias correspondientes.
  Copiar un PNG o un archivo de audio aquí no lo publica automáticamente en Roblox.

## Qué no incluir

- Secretos, datos privados de jugadores ni lógica exclusiva del servidor.
- Mapas y builds del lugar: se mantienen en Team Create.
- Fuentes de Blender y exportaciones pesadas (`.blend`, `.fbx`): se mantienen
  en la carpeta externa compartida.
- Archivos `.rbxm` y `.rbxmx`: la política actual del repositorio los ignora.

Este README conserva la carpeta en Git aunque todavía no haya recursos.
Rojo ignora el Markdown, por lo que no aparece como una instancia en Studio.
