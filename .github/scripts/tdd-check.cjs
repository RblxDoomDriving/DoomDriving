// Comprueba que un PR que cambia src/ también añade o modifica un spec.
// Uso: node tdd-check.cjs <base-ref>   (etiquetas en la variable PR_LABELS, JSON)
const { execFileSync } = require("node:child_process");

const EXEMPT_LABEL = "sin-tests";

function evaluate(files, labels = []) {
  const changed = files.map((f) => f.replace(/\\/g, "/"));
  const sourceFiles = changed.filter((f) => f.startsWith("src/"));
  const hasSpec = changed.some((f) => f.startsWith("tests/specs/"));
  const exempt = labels.includes(EXEMPT_LABEL);
  return { ok: sourceFiles.length === 0 || hasSpec || exempt, sourceFiles, hasSpec, exempt };
}

function main() {
  const base = process.argv[2];
  if (!base) throw new Error("Falta la rama base");
  const out = execFileSync("git", ["diff", "--name-only", "--diff-filter=AMRD", `origin/${base}...HEAD`], {
    encoding: "utf8",
  });
  const files = out.split("\n").filter(Boolean);
  const labels = JSON.parse(process.env.PR_LABELS || "[]");
  const result = evaluate(files, labels);
  if (result.ok) {
    console.log(result.exempt ? `Eximido por la etiqueta ${EXEMPT_LABEL}.` : "TDD: correcto.");
    return;
  }
  console.error("Este PR cambia src/ sin añadir ni modificar ningún spec en tests/specs/:");
  for (const f of result.sourceFiles) console.error(`  - ${f}`);
  console.error(`Añade un spec (rojo → verde → refactor, ver AGENTS.md) o usa la etiqueta ${EXEMPT_LABEL}.`);
  process.exitCode = 1;
}

if (require.main === module) main();
module.exports = { evaluate };
