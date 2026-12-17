const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { test } = require("node:test");

function workflow() {
  return fs.readFileSync(path.join(__dirname, "../workflows/pr-agent.yml"), "utf8")
    .replace(/\r\n/g, "\n");
}

function concurrencyGroup(github) {
  const block = workflow().split("\nconcurrency:\n")[1].split("\njobs:")[0];
  const group = block.match(/group: >-\n([\s\S]*?)\n {2}cancel-in-progress:/);
  assert.ok(group, "La concurrencia debe distinguir eventos elegibles e ignorados");
  const expression = group[1].trim().replace(/^\$\{\{\s*|\s*\}\}$/g, "");
  return new Function("github", "format", `return (${expression});`)(
    github, (pattern, value) => pattern.replace("{0}", value),
  );
}

test("ignored review events cannot cancel an approved run", () => {
  const github = {
    event_name: "pull_request_review", repository: "owner/repo", run_id: 10,
    event: {
      review: { state: "approved", user: { type: "User" }, commit_id: "a" },
      pull_request: { number: 1, state: "open", draft: false,
        head: { sha: "a", repo: { full_name: "owner/repo" } } },
    },
  };
  const approved = concurrencyGroup(github);
  for (const state of ["commented", "changes_requested"]) {
    github.event.review.state = state;
    github.run_id++;
    assert.notEqual(concurrencyGroup(github), approved);
  }
  github.event.review.state = "approved";
  github.event.review.user.type = "Bot";
  assert.notEqual(concurrencyGroup(github), approved);
  github.event_name = "issue_comment";
  github.event = { pull_request: {}, issue: { number: 1, pull_request: {} },
    comment: { body: "/revisor", user: { type: "User" } } };
  assert.equal(concurrencyGroup(github), approved);
  github.event.comment.body = "Comentario normal";
  assert.notEqual(concurrencyGroup(github), approved);
});

test("cancellation is included in the unfinished review notice", () => {
  const source = workflow().split("      - name: Report an unfinished review on the PR")[1];
  assert.match(source, /needs\.prepare\.result == 'cancelled'/);
  assert.match(source, /needs\.review\.result == 'cancelled'/);
});

test("CI pins every setup-node use to the verified v4.4.0 commit", () => {
  const ci = fs.readFileSync(path.join(__dirname, "../workflows/ci.yml"), "utf8");
  const uses = [...ci.matchAll(/uses: actions\/setup-node@([^\r\n]+)/g)];
  assert.ok(uses.length > 0);
  for (const [, ref] of uses) {
    assert.equal(ref.trim(), "49933ea5288caeca8642d1e84afbd3f7d6820020 # v4.4.0");
  }
});
