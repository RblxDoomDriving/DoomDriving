# DoomDriving

Juego de Roblox. Código sincronizado con [Rojo](https://rojo.space).

## Instalación (una sola vez)

1. Instala **Git** y (opcional) **VS Code** con la extensión **Rojo**.
2. Instala **Rokit** (https://github.com/rojo-rbx/rokit/releases) y ejecuta `rokit self-install`.
3. Instala el **plugin de Rojo** en Roblox Studio (Creator Store).
4. Clona el repo y, dentro de la carpeta, ejecuta:
   ```
   rokit install
   ```

## Para trabajar

1. `git pull`
2. `rojo serve` (o en VS Code: Ctrl+Shift+P → Rojo: Open menu → Start)
3. En Studio, abre el lugar del juego y pulsa **Connect** en el plugin de Rojo.

## Estructura

| Carpeta | Va a | Para qué |
|---|---|---|
| `src/server` | ServerScriptService | Lógica del servidor (daño, puntos, guardado) |
| `src/client` | StarterPlayerScripts | Controles, cámara, interfaz |
| `src/shared` | ReplicatedStorage.Shared | Config y módulos comunes |

## Reglas

- **Código en el repo, mapas y builds en Team Create.** No editar scripts directamente en Studio.
- Trabaja en una rama (`feature/lo-que-sea`) y abre un pull request.
- Modelos de Blender (`.blend`, `.fbx`) van en la carpeta compartida, no en el repo.
- Escala: 1 stud ≈ 0,28 m.
