--!strict
-- Reglas puras del reviewer de PRs (DOO-15): qué líneas admiten comentario, qué tipo de
-- revisión toca, el veredicto y el estado que se guarda en la review. No llama a git, a
-- GitHub ni al modelo: eso lo hace tools/reviewer/init.luau. Probado en
-- tests/specs/ReviewRules.spec.luau.
export type Finding = {
	id: string,
	severity: string, -- "bloqueante" | "importante" | "menor" | "previo"
	path: string,
	line: number,
	title: string,
	body: string,
}
export type Lines = { [string]: { [number]: boolean } }
export type State = { sha: string, open: { Finding } }

local Rules = {}

Rules.SEVERITIES = table.freeze({ bloqueante = true, importante = true, menor = true, previo = true })
Rules.MAX_MINOR = 3

local MARKER = "doomdriving-reviewer"

-- Líneas del lado derecho de un diff unificado (nuevas y de contexto), por archivo.
-- GitHub solo acepta comentarios en línea sobre ellas.
function Rules.commentableLines(diff: string): Lines
	local lines: Lines = {}
	local current: { [number]: boolean }? = nil
	local right = 0
	local inHunk = false
	for line in (diff .. "\n"):gmatch("(.-)\r?\n") do
		if line:sub(1, 11) == "diff --git " then
			current = nil
			inHunk = false
		elseif not inHunk and line:sub(1, 4) == "+++ " then
			local path = line:match("^%+%+%+ b/(.+)$")
			if path then
				current = {}
				lines[path] = current
			else
				current = nil -- "+++ /dev/null": archivo borrado
			end
		elseif line:sub(1, 2) == "@@" then
			local start = line:match("^@@ %-%d+,?%d* %+(%d+)")
			right = tonumber(start) or 0
			inHunk = start ~= nil
		elseif inHunk and current then
			local mark = line:sub(1, 1)
			if mark == "+" or mark == " " then
				current[right] = true
				right += 1
			end
		end
	end
	for path, set in lines do
		if next(set) == nil then
			lines[path] = nil
		end
	end
	return lines
end

-- "nada": no hay commits nuevos. "incremental": solo lo nuevo desde `previousSha`.
-- "completa": primera revisión, pedida a mano, o el commit revisado ya no está en la rama.
function Rules.mode(previousSha: string?, headSha: string, previousIsAncestor: boolean, full: boolean): string
	if full or not previousSha then
		return "completa"
	end
	if previousSha == headSha then
		return "nada"
	end
	return if previousIsAncestor then "incremental" else "completa"
end

-- Evento de la review de GitHub. `findings` incluye los bloqueantes anteriores sin resolver.
function Rules.verdict(findings: { Finding }, headChanged: boolean): string
	local blocking = false
	for _, finding in findings do
		if not Rules.SEVERITIES[finding.severity] then
			error(`Severidad desconocida: {finding.severity}`, 2)
		end
		blocking = blocking or finding.severity == "bloqueante"
	end
	if blocking then
		return "REQUEST_CHANGES"
	end
	return if headChanged then "COMMENT" else "APPROVE"
end

-- Reparte los hallazgos entre comentarios en línea y el resumen, y aplica el tope de menores.
function Rules.place(
	findings: { Finding },
	lines: Lines
): { inline: { Finding }, general: { Finding }, omitted: number }
	local inline: { Finding } = {}
	local general: { Finding } = {}
	local minor = 0
	local omitted = 0
	for _, finding in findings do
		if finding.severity == "menor" then
			minor += 1
		end
		if finding.severity == "menor" and minor > Rules.MAX_MINOR then
			omitted += 1
		elseif lines[finding.path] and lines[finding.path][finding.line] then
			table.insert(inline, finding)
		else
			table.insert(general, finding)
		end
	end
	return { inline = inline, general = general, omitted = omitted }
end

local function clean(text: string): string
	local oneLine = text:gsub("[\r\n]+", " "):gsub("|", "/"):gsub("%-%-+>", ""):gsub("<!%-%-", "")
	return oneLine:sub(1, 160)
end

-- Comentario HTML oculto con el commit revisado y los bloqueantes que siguen abiertos.
-- Va al final del cuerpo de la review; la re-review lo lee para saber desde dónde seguir.
function Rules.encodeState(sha: string, findings: { Finding }): string
	local out = { `<!-- {MARKER} sha={sha}` }
	for _, finding in findings do
		if finding.severity == "bloqueante" then
			table.insert(out, `{clean(finding.path)}|{finding.line}|{clean(finding.title)}`)
		end
	end
	table.insert(out, "-->")
	return table.concat(out, "\n")
end

-- Lee el último estado del texto; nil si no hay. Se usa solo sobre reviews de quien lanza el reviewer.
function Rules.decodeState(body: string): State?
	local last: string? = nil
	for block in body:gmatch("<!%-%- " .. MARKER:gsub("%-", "%%-") .. " (.-)%-%->") do
		last = block
	end
	if not last then
		return nil
	end
	local sha = last:match("^sha=(%w+)")
	if not sha then
		return nil
	end
	local open: { Finding } = {}
	for path, line, title in last:gmatch("\n([^|\n]+)|(%d+)|([^\n]*)") do
		table.insert(open, {
			id = `{path}:{line}`,
			severity = "bloqueante",
			path = path,
			line = tonumber(line) :: number,
			title = title,
			body = "",
		})
	end
	return { sha = sha, open = open }
end

return Rules
