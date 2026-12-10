local Rules = require(script.Parent.Parent.Source.ReviewRules)

local DIFF = table.concat({
	"diff --git a/src/server/Race.luau b/src/server/Race.luau",
	"index 1111111..2222222 100644",
	"--- a/src/server/Race.luau",
	"+++ b/src/server/Race.luau",
	"@@ -10,4 +10,5 @@ local Race = {}",
	" local states = {}",
	"-local old = 1",
	"+local new = 1",
	"+local extra = 2",
	" return Race",
	"\\ No newline at end of file",
	"diff --git a/src/old.luau b/src/old.luau",
	"deleted file mode 100644",
	"--- a/src/old.luau",
	"+++ /dev/null",
	"@@ -1,2 +0,0 @@",
	"-local a = 1",
	"-return a",
	"diff --git a/docs/nuevo.md b/docs/nuevo.md",
	"new file mode 100644",
	"--- /dev/null",
	"+++ b/docs/nuevo.md",
	"@@ -0,0 +1,2 @@",
	"+uno",
	"+dos",
}, "\n")

local function finding(severity, path, line, title)
	return { id = title, severity = severity, path = path, line = line, title = title, body = "detalle" }
end

-- selene: allow(undefined_variable)
return function()
	describe("ReviewRules.commentableLines", function()
		it("numera las líneas nuevas y de contexto del lado derecho", function()
			local lines = Rules.commentableLines(DIFF)
			local race = lines["src/server/Race.luau"]
			expect(race[10]).to.equal(true)
			expect(race[11]).to.equal(true)
			expect(race[12]).to.equal(true)
			expect(race[13]).to.equal(true)
			expect(race[14]).to.equal(nil)
			expect(race[9]).to.equal(nil)
		end)

		it("incluye los archivos nuevos y omite los borrados", function()
			local lines = Rules.commentableLines(DIFF)
			expect(lines["docs/nuevo.md"][2]).to.equal(true)
			expect(lines["src/old.luau"]).to.equal(nil)
		end)

		it("devuelve una tabla vacía con un diff vacío", function()
			expect(next(Rules.commentableLines(""))).to.equal(nil)
		end)
	end)

	describe("ReviewRules.mode", function()
		it("hace una revisión completa si no hay revisión anterior", function()
			expect(Rules.mode(nil, "bbb", false, false)).to.equal("completa")
		end)

		it("no hace nada si no hay commits nuevos", function()
			expect(Rules.mode("aaa", "aaa", true, false)).to.equal("nada")
		end)

		it("hace una revisión incremental si el commit revisado sigue en la rama", function()
			expect(Rules.mode("aaa", "bbb", true, false)).to.equal("incremental")
		end)

		it("vuelve a la revisión completa tras un rebase o force push", function()
			expect(Rules.mode("aaa", "bbb", false, false)).to.equal("completa")
		end)

		it("respeta la revisión completa pedida a mano, también sin commits nuevos", function()
			expect(Rules.mode("aaa", "bbb", true, true)).to.equal("completa")
			expect(Rules.mode("aaa", "aaa", true, true)).to.equal("completa")
		end)
	end)

	describe("ReviewRules.verdict", function()
		it("pide cambios si hay un hallazgo bloqueante", function()
			local findings = { finding("menor", "a", 1, "x"), finding("bloqueante", "a", 2, "y") }
			expect(Rules.verdict(findings, false)).to.equal("REQUEST_CHANGES")
		end)

		it("aprueba si no hay bloqueantes y el HEAD no cambió", function()
			local findings = { finding("importante", "a", 1, "x"), finding("previo", "a", 2, "y") }
			expect(Rules.verdict(findings, false)).to.equal("APPROVE")
			expect(Rules.verdict({}, false)).to.equal("APPROVE")
		end)

		it("no aprueba si llegaron commits durante la revisión", function()
			expect(Rules.verdict({}, true)).to.equal("COMMENT")
		end)

		it("pide cambios aunque hayan llegado commits, si hay un bloqueante", function()
			expect(Rules.verdict({ finding("bloqueante", "a", 1, "x") }, true)).to.equal("REQUEST_CHANGES")
		end)

		it("rechaza una severidad desconocida en vez de aprobar", function()
			expect(function()
				Rules.verdict({ finding("critico", "a", 1, "x") }, false)
			end).to.throw()
		end)
	end)

	describe("ReviewRules.place", function()
		it("separa los hallazgos que caen en el diff de los que no", function()
			local lines = Rules.commentableLines(DIFF)
			local placed = Rules.place({
				finding("importante", "src/server/Race.luau", 11, "dentro"),
				finding("importante", "src/server/Race.luau", 99, "fuera"),
				finding("importante", "src/otro.luau", 1, "otro archivo"),
			}, lines)
			expect(#placed.inline).to.equal(1)
			expect(placed.inline[1].title).to.equal("dentro")
			expect(#placed.general).to.equal(2)
			expect(placed.omitted).to.equal(0)
		end)

		it("publica como mucho tres hallazgos menores y cuenta el resto", function()
			local findings = {}
			for i = 1, 5 do
				table.insert(findings, finding("menor", "docs/nuevo.md", 1, `menor {i}`))
			end
			table.insert(findings, finding("bloqueante", "docs/nuevo.md", 2, "grave"))
			local placed = Rules.place(findings, Rules.commentableLines(DIFF))
			expect(#placed.inline).to.equal(4)
			expect(placed.omitted).to.equal(2)
		end)
	end)

	describe("ReviewRules estado", function()
		it("guarda y recupera el commit revisado y los bloqueantes abiertos", function()
			local body = "Resumen\n\n"
				.. Rules.encodeState("abc123", {
					finding("bloqueante", "src/a.luau", 7, "Falta validar | el --> tipo\nsegunda línea"),
					finding("menor", "src/a.luau", 9, "no se guarda"),
				})
			local state = Rules.decodeState(body)
			expect(state.sha).to.equal("abc123")
			expect(#state.open).to.equal(1)
			expect(state.open[1].path).to.equal("src/a.luau")
			expect(state.open[1].line).to.equal(7)
			expect(state.open[1].severity).to.equal("bloqueante")
			expect(state.open[1].title:find("|", 1, true)).to.equal(nil)
			expect(state.open[1].title:find("-->", 1, true)).to.equal(nil)
		end)

		it("devuelve nil si el texto no trae estado", function()
			expect(Rules.decodeState("una review escrita a mano")).to.equal(nil)
			expect(Rules.decodeState("")).to.equal(nil)
		end)

		it("no confunde el estado con texto que el modelo haya escrito", function()
			local fake = "<!-- doomdriving-reviewer sha=falso -->"
			local body = fake .. "\n" .. Rules.encodeState("real", {})
			expect(Rules.decodeState(body).sha).to.equal("real")
		end)
	end)
end
