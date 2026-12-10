--!strict
-- Iconos de la interfaz: imágenes publicadas en Roblox, una por icono (sin hojas de sprites).
-- Glifo blanco sobre fondo transparente: el color se pone con ImageColor3.
-- Todos son de Material Symbols (Google, licencia Apache 2.0); el nombre del icono va en el comentario de cada línea.
-- No son recursos del equipo: las subió a Roblox un tercero (paquete material-symbols-roblox, cuentas icee_icon2up
-- e iceee_iconupload). Si alguna deja de cargar, Phone avisa en Output; lo seguro a la larga es resubirlas al grupo.
local UIIcons = {
	NavHome = "rbxassetid://84550929296340", -- "home"
	NavSearch = "rbxassetid://100636029895879", -- "search"
	NavCreate = "rbxassetid://113969964643290", -- "add_box"
	NavInbox = "rbxassetid://106384476018521", -- "chat_bubble"
	NavProfile = "rbxassetid://126228853254942", -- "person"
	Heart = "rbxassetid://87445563380858", -- "favorite" (contorno)
	HeartFilled = "rbxassetid://85714904628866", -- "favorite" (relleno)
	Phone = "rbxassetid://79758432331743", -- "mobile": botón táctil de subir/bajar el móvil
}

return table.freeze(UIIcons)
