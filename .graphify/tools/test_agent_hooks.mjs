import assert from "node:assert/strict";
import { mkdtemp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { registerGraphifyHooks } from "./agent_hooks.mjs";

async function fixture(t) {
  const directory = await mkdtemp(join(tmpdir(), "graphify-hooks-"));
  t.after(() => rm(directory, { recursive: true, force: true }));
  await mkdir(join(directory, ".graphify/tools"), { recursive: true });
  await writeFile(join(directory, ".graphify/tools/agent-policy.md"), "Politica compartida");
  const hooks = new Map();
  const ctx = {
    session: {
      get: async () => ({ location: { directory } }),
      hook: async (kind, callback) => hooks.set(kind, callback),
    },
  };
  await registerGraphifyHooks(ctx);
  return { directory, hooks, ctx };
}

test("todos los agentes reciben la misma politica, sin alterar permisos ni mensajes", async (t) => {
  const { hooks } = await fixture(t);
  assert.deepEqual([...hooks.keys()], ["context", "compaction", "generate"]);
  for (const hook of hooks.values()) {
    for (const agent of ["build", "plan", "explore", "custom-reviewer"]) {
      const event = { sessionID: "session", agent, system: [], tools: {}, messages: [] };
      await hook(event);
      assert.match(event.system[0].text, /Politica compartida/);
      assert.match(event.system[0].text, /Grafo: ausente/);
      assert.match(event.system[0].text, /Python aislado: ausente/);
      assert.deepEqual(event.tools, {});
      assert.deepEqual(event.messages, []);
      await hook(event);
      assert.equal(event.system.length, 1);
    }
  }
});

test("relee politica y disponibilidad local en cada llamada sin crear artefactos", async (t) => {
  const { directory, hooks } = await fixture(t);
  await mkdir(join(directory, ".graphify/output"));
  await mkdir(join(directory, ".graphify/.venv/Scripts"), { recursive: true });
  await writeFile(join(directory, ".graphify/output/graph.json"), "{}");
  await writeFile(join(directory, ".graphify/.venv/Scripts/python.exe"), "");
  await writeFile(join(directory, ".graphify/tools/agent-policy.md"), "Politica actualizada");
  const event = { sessionID: "session", system: [] };
  await hooks.get("context")(event);
  assert.match(event.system[0].text, /Politica actualizada/);
  assert.match(event.system[0].text, /Grafo: presente/);
  assert.match(event.system[0].text, /Python aislado: presente/);
  assert.equal(await readFile(join(directory, ".graphify/output/graph.json"), "utf8"), "{}");
  await assert.rejects(readFile(join(directory, ".graphify/corpus/README.md.md")), { code: "ENOENT" });
});

test("usa el directorio de la sesion y no filtra politica a otros proyectos", async (t) => {
  const { directory, hooks, ctx } = await fixture(t);
  const otherDirectory = join(directory, "otro-proyecto");
  await mkdir(otherDirectory);
  ctx.session.get = async ({ sessionID }) => ({
    location: { directory: sessionID === "other-project" ? otherDirectory : directory },
  });
  const event = { sessionID: "other-project", system: [] };
  await hooks.get("context")(event);
  assert.deepEqual(event.system, []);
  event.sessionID = "original-project";
  await hooks.get("context")(event);
  assert.match(event.system[0].text, /Politica compartida/);
});
