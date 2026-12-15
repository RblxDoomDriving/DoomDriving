const test = require("node:test");
const assert = require("node:assert/strict");
const { evaluate } = require("./tdd-check.cjs");

test("pasa si no cambia src/", () => {
  assert.equal(evaluate(["README.md", "docs/contratos.md"]).ok, true);
});

test("falla si cambia src/ sin spec", () => {
  const r = evaluate(["src/server/Track.luau"]);
  assert.equal(r.ok, false);
  assert.deepEqual(r.sourceFiles, ["src/server/Track.luau"]);
});

test("pasa si cambia src/ con un spec", () => {
  assert.equal(evaluate(["src/server/Track.luau", "tests/specs/Track.spec.luau"]).ok, true);
});

test("un cambio en tests/ fuera de specs no cuenta como spec", () => {
  assert.equal(evaluate(["src/a.luau", "tests/README.md"]).ok, false);
});

test("la etiqueta sin-tests exime", () => {
  assert.equal(evaluate(["src/a.luau"], ["sin-tests"]).ok, true);
});

test("normaliza separadores de Windows", () => {
  assert.equal(evaluate(["src\\a.luau", "tests\\specs\\A.spec.luau"]).ok, true);
});
