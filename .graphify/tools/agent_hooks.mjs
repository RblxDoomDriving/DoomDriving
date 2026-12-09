import { access, readFile } from "node:fs/promises";
import { join } from "node:path";

const MARKER = "<graphify-agent-policy>";

async function exists(path) {
  try {
    await access(path);
    return true;
  } catch (error) {
    if (error.code === "ENOENT" || error.code === "ENOTDIR") return false;
    throw error;
  }
}

// No Python, shell commands, graph generation or changes to agent permissions.
export async function registerGraphifyHooks(ctx) {
  const inject = async (event) => {
    const session = await ctx.session.get({ sessionID: event.sessionID });
    const directory = session.location.directory;
    let policy;
    try {
      policy = await readFile(join(directory, ".graphify/tools/agent-policy.md"), "utf8");
    } catch (error) {
      if (error.code === "ENOENT" || error.code === "ENOTDIR") return;
      throw error;
    }
    const [graph, python] = await Promise.all([
      exists(join(directory, ".graphify/output/graph.json")),
      exists(join(directory, ".graphify/.venv/Scripts/python.exe")),
    ]);
    const text = `${MARKER}
${policy.trim()}

Estado local (solo existencia; no valida contenido ni vigencia):
Grafo: ${graph ? "presente" : "ausente"}.
Python aislado: ${python ? "presente" : "ausente"}.
</graphify-agent-policy>`;
    const previous = event.system.find((part) => part.type === "text" && part.text.startsWith(MARKER));
    if (previous) previous.text = text;
    else event.system.push({ type: "text", text });
  };

  // All agents/providers, including continuations and calls after compaction.
  // Titles intentionally do not need repository knowledge.
  for (const kind of ["context", "compaction", "generate"]) {
    await ctx.session.hook(kind, inject);
  }
}
