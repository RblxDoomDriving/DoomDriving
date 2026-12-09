const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");

const workflow = fs.readFileSync(path.join(__dirname, "../workflows/testez-approved.yml"), "utf8");
const policy = fs.readFileSync(path.join(__dirname, "approval-policy.cjs"), "utf8");
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
const trustedSha = "b".repeat(40);
const approvedSha = "a".repeat(40);
const checks = [
  "Validar aprobación vigente antes de ejecutar código",
  "Revalidar aprobación al finalizar",
];

function scriptFor(name) {
  const start = workflow.indexOf(`      - name: ${name}`);
  assert.notEqual(start, -1);
  const next = workflow.indexOf("\n      - name:", start);
  const step = workflow.slice(start, next === -1 ? undefined : next);
  const script = step.split("          script: |")[1];
  assert.ok(script);
  return new AsyncFunction("github", "context", "core", "require", "process",
    script.split("\n").map((line) => line.replace(/^ {12}/, "")).join("\n"));
}

function harness(permission = "write") {
  const calls = [];
  const outputs = {};
  const review = {
    id: 7, state: "APPROVED", commit_id: approvedSha, user: { id: 2, login: "reviewer" },
  };
  const pr = { state: "open", draft: false, user: { id: 1 }, head: { sha: approvedSha } };
  const context = {
    repo: { owner: "owner", repo: "repo" },
    payload: {
      action: "submitted",
      repository: { default_branch: "main" },
      review: { ...review, state: "approved" },
      pull_request: { number: 1, head: { sha: approvedSha } },
    },
  };
  const github = {
    rest: {
      repos: {
        async getCollaboratorPermissionLevel(params) {
          calls.push("permission");
          assert.equal(params.username, "reviewer");
          return { data: { permission } };
        },
        async getCommit(params) {
          calls.push("commit");
          assert.equal(params.ref, "main");
          return { data: { sha: trustedSha } };
        },
        async getContent(params) {
          calls.push("policy");
          assert.equal(params.ref, trustedSha);
          assert.equal(params.path, ".github/scripts/approval-policy.cjs");
          return { data: { encoding: "base64", content: Buffer.from(policy).toString("base64") } };
        },
      },
      pulls: {
        async get() { return { data: pr }; },
        listReviews() {},
      },
    },
    async paginate() { return [review]; },
  };
  return {
    calls, outputs, pr, review,
    run: (name) => scriptFor(name)(
      github, context, { setOutput: (key, value) => { outputs[key] = value; } },
      (name) => {
        // No workspace module may execute, even if it exports permissive checks.
        assert.equal(name, "node:assert/strict");
        return require(name);
      },
      { env: { GITHUB_WORKSPACE: "/untrusted-pr", TRUSTED_POLICY_SHA: trustedSha } },
    ),
  };
}

test("autoriza antes del checkout y fija todas las acciones por SHA", () => {
  assert.ok(workflow.indexOf(checks[0]) < workflow.indexOf("uses: actions/checkout@"));
  for (const [, action] of workflow.matchAll(/uses: (\S+)/g)) {
    assert.match(action, /@[a-f0-9]{40}$/);
  }
  assert.match(workflow, /TRUSTED_POLICY_SHA: \$\{\{ steps\.approval\.outputs\.policy-sha \}\}/);
});

for (const name of checks) {
  test(`${name}: carga exclusivamente la política de confianza`, async () => {
    const h = harness();
    await h.run(name);
    assert.equal(h.calls[0], "permission");
    assert.ok(h.calls.includes("policy"));
    if (name === checks[0]) {
      assert.equal(h.outputs["policy-sha"], trustedSha);
    } else {
      assert.ok(!h.calls.includes("commit"), "La revalidación debe conservar la revisión inicial");
    }
  });

  for (const permission of ["read", "triage", "none"]) {
    test(`${name}: rechaza permiso ${permission} antes de cargar código`, async () => {
      const h = harness(permission);
      await assert.rejects(h.run(name), /permiso de escritura/);
      assert.deepEqual(h.calls, ["permission"]);
    });
  }

  test(`${name}: rechaza una aprobación retirada`, async () => {
    const h = harness();
    h.review.state = "DISMISSED";
    await assert.rejects(h.run(name), /aprobación fue retirada/);
  });

  test(`${name}: rechaza cambios posteriores al commit aprobado`, async () => {
    const h = harness();
    h.pr.head.sha = "c".repeat(40);
    await assert.rejects(h.run(name), /commits nuevos/);
  });
}
