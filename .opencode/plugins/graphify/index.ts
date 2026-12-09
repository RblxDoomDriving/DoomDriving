import { Plugin } from "@opencode/plugin";
import { registerGraphifyHooks } from "../../../.graphify/tools/agent_hooks.mjs";

export default Plugin.define({
  id: "doomdriving.graphify",
  async setup(ctx) {
    await registerGraphifyHooks(ctx);
  },
});
