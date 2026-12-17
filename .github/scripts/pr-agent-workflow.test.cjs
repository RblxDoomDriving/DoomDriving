const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");

function workflow() {
  return fs.readFileSync(path.join(__dirname, "../workflows/pr-agent.yml"), "utf8")
    .replace(/\r\n/g, "\n");
}

function scriptFor(name) {
  const step = workflow().split(`      - name: ${name}\n`)[1];
  assert.ok(step, `Missing step: ${name}`);
  const source = step.split("          script: |\n")[1]
    .split("\n      - name:")[0]
    .split(/\n {2}\w+:\n/)[0]
    .split("\n").map((line) => line.replace(/^ {12}/, "")).join("\n");
  const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
  return new AsyncFunction("github", "context", "core", "require", "process", source);
}

test("token budget leaves input capacity after reserving the maximum output", () => {
  const source = workflow();
  const total = Number(source.match(/CONFIG\.MAX_MODEL_TOKENS: "(\d+)"/)?.[1]);
  const output = Number(source.match(/CONFIG\.MAX_OUTPUT_TOKENS: "(\d+)"/)?.[1]);
  assert.equal(output, 50000);
  assert.ok(total - output >= 32000, "Reservar al menos 32000 tokens para prompt, contexto y diff");
});

function validateApproval() {
  return scriptFor("Validar aprobación humana vigente y PR interno");
}

function harness() {
  const sha = "a".repeat(40);
  const review = {
    id: 7, state: "APPROVED", commit_id: sha,
    user: { id: 2, login: "reviewer", type: "User" },
  };
  const pr = {
    number: 1, state: "open", draft: false, user: { id: 1 },
    head: { sha, repo: { full_name: "owner/repo" } },
    base: { sha: "b".repeat(40), repo: { full_name: "owner/repo" } },
  };
  const context = {
    repo: { owner: "owner", repo: "repo" },
    payload: {
      action: "submitted", repository: { full_name: "owner/repo", default_branch: "main" },
      review: { ...review, state: "approved" },
      pull_request: structuredClone(pr),
    },
  };
  const state = { permission: "write", reviews: [review], timeline: [] };
  const listEventsForTimeline = () => {};
  const github = {
    rest: {
      repos: {
        async compareCommitsWithBasehead({ basehead }) {
          const [base, head] = basehead.split("...");
          return { data: { status: base === head ? "identical" : "ahead" } };
        },
        async getCommit() { return { data: { sha: "d".repeat(40) } }; },
        async getContent(params) {
          assert.equal(params.path, ".github/scripts/revisor-policy.cjs");
          return { data: { encoding: "base64", content: Buffer.from(
            fs.readFileSync(path.join(__dirname, "revisor-policy.cjs"), "utf8")
          ).toString("base64") } };
        },
        async getCollaboratorPermissionLevel() {
        return { data: { permission: state.permission } };
      } },
      pulls: {
        async get() { return { data: pr }; },
        listReviews() {},
      },
      issues: { listEventsForTimeline },
    },
    async paginate(method) { return method === listEventsForTimeline ? state.timeline : state.reviews; },
  };
  const outputs = {};
  const core = { setOutput(name, value) { outputs[name] = value; } };
  return { context, github, state, pr, review, core, outputs };
}

test("PR-Agent is isolated, immutable and configured only for Claude review", () => {
  const source = workflow();
  assert.match(source, /pull_request_review:\s+types: \[submitted\]/);
  assert.doesNotMatch(source, /pull_request_target:|workflow_dispatch:/);
  assert.match(source, /issue_comment:\s+types: \[created\]/);
  const reviewJob = source.split("\n  review:\n")[1].split("\n  audit:\n")[0];
  assert.doesNotMatch(reviewJob, /actions\/checkout/);
  assert.match(reviewJob, /needs: prepare/);
  assert.match(source, /github\.event\.review\.state == 'approved'/);
  assert.match(source, /github\.event\.review\.commit_id == github\.event\.pull_request\.head\.sha/);
  assert.match(source, /github\.event\.pull_request\.head\.repo\.full_name == github\.repository/);
  assert.match(source, /docker:\/\/pragent\/pr-agent@sha256:[a-f0-9]{64}/);
  assert.match(source, /pull-requests: write/);
  assert.doesNotMatch(source, /contents: write|issues: write|write-all/);
  assert.match(source, /ANTHROPIC\.KEY: \$\{\{ secrets\.ANTHROPIC_KEY \}\}/);
  assert.match(source, /CONFIG\.MODEL: \$\{\{ vars\.PR_AGENT_MODEL \}\}/);
  assert.match(source, /CONFIG\.FALLBACK_MODELS: '\[\]'/);
  assert.match(source, /CONFIG\.USE_REPO_SETTINGS_FILE: "false"/);
  assert.match(source, /CONFIG\.USE_GLOBAL_SETTINGS_FILE: "false"/);
  assert.match(source, /entrypoint: python/);
  assert.match(source, /-m pr_agent\.cli/);
  assert.match(source, /--json-output=\/github\/workspace\/pr-agent-review.json/);
  assert.match(source, /CONFIG\.RESPONSE_LANGUAGE: es-ES/);
  assert.match(source, /CONFIG\.MAX_OUTPUT_TOKENS: "50000"/);
  assert.match(source, /PR_REVIEWER\.PER_COMMIT_REVIEW: "false"/);
  assert.match(source, /CONFIG\.SKIP_UNCHANGED_DIFF: "false"/);
});

test("accepts a current internal approval by a writer", async () => {
  const h = harness();
  await validateApproval()(h.github, h.context, h.core, require);
  assert.equal(h.outputs["head-sha"], h.pr.head.sha);
  assert.equal(h.outputs["base-sha"], h.pr.base.sha);
});

for (const step of ["Validar aprobación humana vigente y PR interno", "Revalidar aprobación después del escaneo"]) {
  test(`${step}: /revisor accepts an automatically dismissed approval`, async () => {
    const h = harness();
    h.review.state = "DISMISSED";
    h.pr.head.sha = "c".repeat(40);
    h.context.payload.action = "created";
    h.context.payload.issue = { number: 1, pull_request: {} };
    h.context.payload.comment = { body: "/revisor", user: { id: 1, login: "author", type: "User" } };
    delete h.context.payload.review;
    delete h.context.payload.pull_request;
    h.state.timeline = [{ event: "review_dismissed",
      dismissed_review: { review_id: h.review.id, state: "approved", dismissal_commit_id: h.pr.head.sha } }];
    await scriptFor(step)(h.github, h.context, h.core, require, {
      env: { SCANNED_SHA: h.pr.head.sha, SCANNED_BASE: h.pr.base.sha,
        TRUSTED_POLICY_SHA: "d".repeat(40) },
    });
  });

  test(`${step}: ignores deleted review authors`, async () => {
    const h = harness();
    h.state.reviews.push({ ...h.review, id: 8, user: null });
    await scriptFor(step)(h.github, h.context, h.core, require, {
      env: { SCANNED_SHA: h.pr.head.sha, SCANNED_BASE: h.pr.base.sha,
        TRUSTED_POLICY_SHA: "d".repeat(40) },
    });
  });
}

const rejectedCases = {
  "fork": (h) => { h.pr.head.repo.full_name = "external/repo"; },
  "closed PR": (h) => { h.pr.state = "closed"; },
  "draft": (h) => { h.pr.draft = true; },
  "new commits": (h) => { h.pr.head.sha = "b".repeat(40); },
  "old event SHA": (h) => { h.context.payload.pull_request.head.sha = "b".repeat(40); },
  "comment event": (h) => { h.context.payload.review.state = "commented"; },
  "wrong action": (h) => { h.context.payload.action = "edited"; },
  "read-only reviewer": (h) => { h.state.permission = "read"; },
  "self approval": (h) => { h.pr.user.id = 2; },
  "bot approval": (h) => { h.context.payload.review.user.type = "Bot"; },
  "withdrawn approval": (h) => { h.state.reviews = [{ ...h.review, state: "DISMISSED" }]; },
  "later change request": (h) => {
    h.state.reviews.push({ ...h.review, id: 8, state: "CHANGES_REQUESTED" });
  },
  "superseded approval": (h) => {
    h.state.reviews.push({ ...h.review, id: 8 });
  },
};

for (const [name, change] of Object.entries(rejectedCases)) {
  test(`rejects ${name}`, async () => {
    const h = harness();
    change(h);
    await assert.rejects(() => validateApproval()(h.github, h.context, h.core, require));
  });
}

test("later comments and other reviewers do not invalidate the triggering approval", async () => {
  const h = harness();
  h.state.reviews.push(
    { ...h.review, id: 8, state: "COMMENTED" },
    { ...h.review, id: 9, user: { id: 3 }, state: "CHANGES_REQUESTED" },
  );
  await validateApproval()(h.github, h.context, h.core, require);
});

test("full checkout and critical scanner run without provider secrets or PR scripts", () => {
  const source = workflow();
  const prepare = source.split("\n  prepare:\n")[1].split("\n  review:\n")[0];
  assert.match(prepare, /actions\/checkout@[a-f0-9]{40} # v7/);
  assert.match(prepare, /fetch-depth: 0/);
  assert.match(prepare, /persist-credentials: false/);
  assert.doesNotMatch(prepare, /secrets\.ANTHROPIC|pull-requests: write|continue-on-error|npm |lune /);
  assert.match(prepare, /git merge-base "\$BASE_SHA" "\$APPROVED_SHA"/);
  assert.match(prepare, /--no-ext-diff --no-textconv/);
  assert.match(prepare, /sha256sum --check --status/);
  assert.match(prepare, /--ignore-gitleaks-allow/);
  assert.match(prepare, /useDefault = true/);
  assert.match(prepare, /--gitleaks-ignore-path/);
  assert.match(prepare, /--redact=100/);
  assert.match(prepare, /--log-level error/);
  assert.match(prepare, /-s history\.log \|\| -s messages\.log/);
  assert.match(prepare, /--exit-code 42/);
  assert.match(prepare, /--diff-merges=first-parent/);
  assert.match(prepare, /"\$SCANNER" git/);
  assert.match(prepare, /"\$SCANNER" stdin/);
  assert.match(prepare, /CRÍTICO/);
  assert.match(prepare, /exit 1/);
  assert.doesNotMatch(prepare, /upload-artifact/);
});

for (const [name, change] of Object.entries({
  "new unscanned head": (h) => { h.pr.head.sha = "c".repeat(40); },
  "changed base": (h) => { h.pr.base.sha = "c".repeat(40); },
  "withdrawn approval after scan": (h) => { h.review.state = "DISMISSED"; },
  "lost write permission": (h) => { h.state.permission = "read"; },
  "PR closed during scan": (h) => { h.pr.state = "closed"; },
})) {
  test(`revalidation blocks Claude for ${name}`, async () => {
    const h = harness();
    const env = { SCANNED_SHA: h.pr.head.sha, SCANNED_BASE: h.pr.base.sha };
    change(h);
    await assert.rejects(() => scriptFor("Revalidar aprobación después del escaneo")(
      h.github, h.context, h.core, require, { env },
    ));
  });
}

test("revalidation accepts the scanned SHA and base with a current approval", async () => {
  const h = harness();
  await scriptFor("Revalidar aprobación después del escaneo")(
    h.github, h.context, h.core, require,
    { env: { SCANNED_SHA: h.pr.head.sha, SCANNED_BASE: h.pr.base.sha } },
  );
});

test("/revisor reaches prepare and revalidation after a fix commit", async () => {
  const h = harness();
  h.pr.head.sha = "c".repeat(40);
  h.context.payload.action = "created";
  h.context.payload.issue = { number: 1, pull_request: {} };
  h.context.payload.comment = {
    body: "/revisor", user: { id: 1, login: "author", type: "User" },
  };
  delete h.context.payload.review;
  delete h.context.payload.pull_request;
  await validateApproval()(h.github, h.context, h.core, require);
  assert.equal(h.outputs["head-sha"], h.pr.head.sha);
  await scriptFor("Revalidar aprobación después del escaneo")(
    h.github, h.context, h.core, require,
    { env: { SCANNED_SHA: h.pr.head.sha, SCANNED_BASE: h.pr.base.sha,
      TRUSTED_POLICY_SHA: "d".repeat(40) } },
  );
});

for (const [name, expected, mutate] of [
  ["clean", "APPROVE", () => {}],
  ["medium finding", "REQUEST_CHANGES", (h, data) => {
    data.review.key_issues_to_review.push({ issue_header: "[MEDIO] Fallo" });
  }],
  ["incomplete", "COMMENT", (h, data) => { data.coverage.failed_chunks = 1; }],
  ["head changed", null, h => { h.pr.head.sha = "c".repeat(40); }],
  ["base changed", null, h => { h.pr.base.sha = "c".repeat(40); }],
  ["approval withdrawn", null, h => { h.review.state = "DISMISSED"; }],
]) {
  test(`formal decision: ${name}`, async () => {
    const h = harness();
    const env = {
      SCANNED_SHA: h.pr.head.sha, SCANNED_BASE: h.pr.base.sha,
      TRUSTED_POLICY_SHA: "d".repeat(40), GITHUB_WORKSPACE: "/empty",
    };
    const data = {
      review: { key_issues_to_review: [], security_concerns: "No" },
      coverage: { total_chunks: 1, failed_chunks: 0,
        files_not_reviewed: [], files_partially_reviewed: [] },
    };
    let published;
    let failed = false;
    h.core.setFailed = () => { failed = true; };
    h.github.rest.pulls.createReview = async params => { published = params; };
    mutate(h, data);
    const requireMock = name => name === "node:fs/promises"
      ? { async readFile() { return JSON.stringify(data); } } : require(name);
    const run = () => scriptFor("Publicar decisión formal en GitHub")(
      h.github, h.context, h.core, requireMock, { env },
    );
    if (!expected) {
      await assert.rejects(run);
      assert.equal(published, undefined);
    } else {
      await run();
      assert.equal(published.event, expected);
      assert.equal(published.commit_id, env.SCANNED_SHA);
      assert.equal(failed, expected === "COMMENT");
    }
  });
}

test("Luau prompt reviews real project contracts and never claims runtime validation", () => {
  const source = workflow();
  for (const text of [
    "--!strict", "RemoteEvents", "NaN", "Disconnect", "ViewportFrame",
    "docs/contratos.md", "Config.LANE_X", "tests/specs/", "CRÍTICO",
    "merge base", "incremental", "TestEZ", "StyLua", "Selene",
  ]) assert.ok(source.includes(text), `Missing review criterion: ${text}`);
});

test("audit uploads only an explicit execution summary and failure stays red", () => {
  const source = workflow();
  assert.match(source, /name: Upload review execution log/);
  assert.match(source, /name: Report an unfinished review on the PR/);
  assert.match(source, /retention-days: 7/);
  assert.match(source, /if-no-files-found: warn/);
  assert.doesNotMatch(source, /continue-on-error: true/);
  assert.doesNotMatch(source, /claude-execution-output\.json/);
  assert.match(source, /pr-agent-execution-output\.json/);
});

for (const model of ["anthropic/claude-test", "not-a-model"]) {
  test(`execution summary sanitizes metadata (${model})`, async () => {
    let written;
    const requireMock = (name) => {
      assert.equal(name, "node:fs/promises");
      return { async writeFile(file, value) {
        assert.ok(file.endsWith("/pr-agent-execution-output.json"));
        written = JSON.parse(value);
      } };
    };
    const env = {
      RUNNER_TEMP: "/tmp", PREPARE_RESULT: "success", REVIEW_RESULT: "failure",
      SCAN_STATUS: "clean", APPROVED_SHA: "a".repeat(40), BASE_SHA: "b".repeat(40),
      MERGE_BASE: "c".repeat(40), MODEL: model, PR_NUMBER: "18",
      GITHUB_SERVER_URL: "https://github.com", GITHUB_REPOSITORY: "owner/repo",
      GITHUB_RUN_ID: "123", GITHUB_RUN_ATTEMPT: "1",
    };
    await scriptFor("Crear resumen seguro de ejecución")({}, {}, {}, requireMock, { env });
    assert.equal(written.review_result, "failure");
    assert.equal(written.secret_scan, "clean");
    assert.equal(written.model, model.startsWith("anthropic/") ? model : null);
    assert.equal(written.token_counts, null);
    assert.equal(written.turn_by_turn_trace_available, false);
    assert.ok(!JSON.stringify(written).includes("Secret"));
  });
}

test("cancelled review posts an explicit unfinished notice", async () => {
  const h = harness();
  h.context.serverUrl = "https://github.com";
  h.context.runId = 123;
  let body;
  h.github.rest.issues = { async createComment(params) { body = params.body; } };
  await scriptFor("Report an unfinished review on the PR")(h.github, h.context, {}, require, {
    env: { SCAN_STATUS: "clean", PREPARE_RESULT: "success", REVIEW_RESULT: "cancelled" },
  });
  assert.match(body, /Se canceló/);
  assert.match(body, /no se completó/);
});

for (const scanStatus of ["findings", "error", "clean"]) {
  test(`unfinished review comment is safe (${scanStatus})`, async () => {
    const h = harness();
    h.context.serverUrl = "https://github.com";
    h.context.runId = 123;
    let body;
    h.github.rest.issues = { async createComment(params) { body = params.body; } };
    const env = { SCAN_STATUS: scanStatus, PREPARE_RESULT: "failure", REVIEW_RESULT: "skipped" };
    await scriptFor("Report an unfinished review on the PR")(h.github, h.context, {}, require, { env });
    if (scanStatus !== "clean") assert.match(body, /CRÍTICO/);
    assert.match(body, /no se completó/i);
    assert.doesNotMatch(body, /sk-ant-|ghp_|APPROVED/);
  });
}
