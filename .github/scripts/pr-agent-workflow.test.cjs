const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");

function workflow() {
  return fs.readFileSync(path.join(__dirname, "../workflows/pr-agent.yml"), "utf8");
}

function validateApproval() {
  const source = workflow().split("          script: |\n")[1]
    .split("\n      - name:")[0]
    .split("\n").map((line) => line.replace(/^ {12}/, "")).join("\n");
  const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor;
  return new AsyncFunction("github", "context", "core", "require", source);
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
    base: { repo: { full_name: "owner/repo" } },
  };
  const context = {
    repo: { owner: "owner", repo: "repo" },
    payload: {
      action: "submitted", repository: { full_name: "owner/repo" },
      review: { ...review, state: "approved" },
      pull_request: structuredClone(pr),
    },
  };
  const state = { permission: "write", reviews: [review] };
  const github = {
    rest: {
      repos: { async getCollaboratorPermissionLevel() {
        return { data: { permission: state.permission } };
      } },
      pulls: {
        async get() { return { data: pr }; },
        listReviews() {},
      },
    },
    async paginate() { return state.reviews; },
  };
  return { context, github, state, pr, review };
}

test("PR-Agent is isolated, immutable and configured only for Claude review", () => {
  const source = workflow();
  assert.match(source, /pull_request_review:\s+types: \[submitted\]/);
  assert.doesNotMatch(source, /pull_request_target:|actions\/checkout|workflow_dispatch:|issue_comment:/);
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
  assert.match(source, /GITHUB_ACTION_CONFIG\.REVIEW_STATES: '\["approved"\]'/);
  assert.match(source, /GITHUB_ACTION_CONFIG\.REVIEW_COMMANDS: '\["\/review"\]'/);
  assert.match(source, /CONFIG\.RESPONSE_LANGUAGE: es-ES/);
});

test("accepts a current internal approval by a writer", async () => {
  const h = harness();
  await validateApproval()(h.github, h.context, {}, require);
});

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
    await assert.rejects(() => validateApproval()(h.github, h.context, {}, require));
  });
}

test("later comments and other reviewers do not invalidate the triggering approval", async () => {
  const h = harness();
  h.state.reviews.push(
    { ...h.review, id: 8, state: "COMMENTED" },
    { ...h.review, id: 9, user: { id: 3 }, state: "CHANGES_REQUESTED" },
  );
  await validateApproval()(h.github, h.context, {}, require);
});
