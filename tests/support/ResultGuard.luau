local ResultGuard = {}

function ResultGuard.check(results)
	assert(results.failureCount == 0, `TestEZ: {results.failureCount} pruebas fallidas`)
	assert(#results.errors == 0, "TestEZ: errores durante la planificación o ejecución")
	assert(results.successCount > 0, "TestEZ: no se ejecutó ninguna prueba")
	assert(results.skippedCount == 0, "TestEZ: no se permiten pruebas omitidas")
	local modified = results.planNode:findNodes(function(node)
		return node.modifier == "Focus" or node.modifier == "Skip"
	end)
	assert(#modified == 0, "TestEZ: elimina FOCUS/SKIP, fit/xit y fdescribe/xdescribe")
end

return ResultGuard
