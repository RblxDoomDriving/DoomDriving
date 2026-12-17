const assert = require("node:assert/strict");
const { test } = require("node:test");
const fs = require("node:fs");
const path = require("node:path");

function policy() { return require("./revisor-policy.cjs"); }
function harness() {
  const sha = "a".repeat(40);
  const human = { id: 2, login: "human", type: "User" };
  const review = { id: 7, state: "APPROVED", commit_id: sha, user: human };
  const pr = {
    number: 1, state: "open", draft: false, user: { id: 1 },
    head: { sha, repo: { full_name: "owner/repo" } },
    base: { sha: "b".repeat(40), repo: { full_name: "owner/repo" } },
  };
  const event = {
    action: "created", repository: { full_name: "owner/repo" },
    issue: { number: 1, pull_request: {} },
    comment: { body: "/revisor", user: { id: 1, login: "author", type: "User" } },
  };
  const state = { reviews: [review], permission: "write", timeline: [], compareCalls: [], comparisons: ["ahead", "identical"] };
  const listReviews = () => {};
  const listEventsForTimeline = () => {};
  const github = {
    rest: { repos: { async getCollaboratorPermissionLevel() {
      return { data: { permission: state.permission } };
    }, async compareCommitsWithBasehead(params) {
      state.compareCalls.push(params.basehead);
      return { data: { status: state.comparisons[state.compareCalls.length - 1] } };
    } }, pulls: { listReviews }, issues: { listEventsForTimeline } },
    async paginate(method) { return method === listReviews ? state.reviews : state.timeline; },
  };
  return { pr, event, state, github, review };
}
const clean = () => ({
  review: { key_issues_to_review: [], security_concerns: "No" },
  coverage: { total_chunks: 1, failed_chunks: 0, files_not_reviewed: [], files_partially_reviewed: [] },
});

test("/revisor is wired to the full review job and a formal GitHub review", () => {
  const source = fs.readFileSync(path.join(__dirname, "../workflows/pr-agent.yml"), "utf8");
  assert.match(source, /issue_comment:\s+types: \[created\]/);
  assert.match(source, /\/revisor/);
  assert.match(source, /--json-output=/);
  assert.match(source, /pulls\.createReview/);
});
test("re-review accepts the previous human approval after a fix commit", async () => {
  const h = harness();
  h.pr.head.sha = "c".repeat(40);
  const result = await policy().authorize(h.github, h.event, h.pr);
  assert.equal(result.id, 7);
});
test("re-review ignores historical reviews by deleted users", async () => {
  const h = harness();
  h.state.reviews.push({ ...h.review, id: 8, user: null });
  assert.equal((await policy().authorize(h.github, h.event, h.pr)).id, 7);
});

function staleApproval() {
  const h = harness();
  h.review.state = "DISMISSED";
  h.pr.head.sha = "c".repeat(40);
  h.state.timeline = [{
    event: "review_dismissed",
    dismissed_review: { review_id: h.review.id, state: "approved",
      dismissal_commit_id: h.pr.head.sha, dismissal_message: null },
  }];
  return h;
}

test("re-review accepts an approval automatically dismissed by a new commit", async () => {
  const h = staleApproval();
  assert.equal((await policy().authorize(h.github, h.event, h.pr)).id, h.review.id);
  assert.deepEqual(h.state.compareCalls, [
    `${h.review.commit_id}...${h.pr.head.sha}`, `${h.pr.head.sha}...${h.pr.head.sha}`,
  ]);
});
test("automatic dismissal remains valid after further descendant fixes", async () => {
  const h = staleApproval();
  h.pr.head.sha = "d".repeat(40);
  h.state.comparisons = ["ahead", "ahead"];
  assert.equal((await policy().authorize(h.github, h.event, h.pr)).id, h.review.id);
});
for (const [name, mutate] of Object.entries({
  "manual dismissal with a convincing message": h => {
    h.state.timeline[0].dismissed_review.dismissal_commit_id = null;
    h.state.timeline[0].dismissed_review.dismissal_message = "Dismissed automatically after new commits";
  },
  "dismissed changes request": h => { h.state.timeline[0].dismissed_review.state = "changes_requested"; },
  "another review's dismissal": h => { h.state.timeline[0].dismissed_review.review_id = 99; },
  "missing timeline evidence": h => { h.state.timeline = []; },
  "ambiguous duplicate evidence": h => { h.state.timeline.push(structuredClone(h.state.timeline[0])); },
  "invalid dismissal SHA": h => { h.state.timeline[0].dismissed_review.dismissal_commit_id = "bad"; },
  "no new commit": h => { h.state.comparisons = ["identical", "identical"]; },
  "rewritten approval history": h => { h.state.comparisons = ["diverged", "ahead"]; },
  "dismissal commit outside current history": h => { h.state.comparisons = ["ahead", "diverged"]; },
  "newer human request for changes": h => {
    h.state.reviews.push({ ...h.review, id: 8, state: "CHANGES_REQUESTED" });
  },
  "newer manual withdrawal": h => {
    h.state.reviews.push({ ...h.review, id: 8 });
    h.state.timeline.push({ event: "review_dismissed",
      dismissed_review: { review_id: 8, state: "approved", dismissal_commit_id: null } });
  },
  "reviewer lost write permission": h => {
    h.github.rest.repos.getCollaboratorPermissionLevel = async ({ username }) =>
      ({ data: { permission: username === "human" ? "read" : "write" } });
  },
})) {
  test(`automatic dismissal does not authorize ${name}`, async () => {
    const h = staleApproval(); mutate(h);
    await assert.rejects(() => policy().authorize(h.github, h.event, h.pr));
  });
}
for (const [name, mutate] of Object.entries({
  "no human approval": h => { h.state.reviews = []; },
  "human withdrawal": h => { h.review.state = "DISMISSED"; },
  "human changes requested": h => { h.state.reviews.push({ ...h.review, id: 8, state: "CHANGES_REQUESTED" }); },
  "bot approval": h => { h.review.user.type = "Bot"; },
  "self approval": h => { h.review.user.id = 1; },
  "unauthorized requester": h => { h.state.permission = "read"; },
  "bot requester": h => { h.event.comment.user.type = "Bot"; },
  "command arguments": h => { h.event.comment.body = "/revisor --config.enable_auto_approval=true"; },
  "ordinary issue": h => { delete h.event.issue.pull_request; },
  "edited comment": h => { h.event.action = "edited"; },
  "fork": h => { h.pr.head.repo.full_name = "other/repo"; },
  "draft": h => { h.pr.draft = true; },
  "closed": h => { h.pr.state = "closed"; },
})) {
  test(`re-review rejects ${name}`, async () => {
    const h = harness(); mutate(h);
    await assert.rejects(() => policy().authorize(h.github, h.event, h.pr));
  });
}
test("initial approval still requires the current commit and triggering review", async () => {
  const h = harness();
  h.event = { ...h.event, action: "submitted", review: { ...h.review, state: "approved" },
    pull_request: structuredClone(h.pr) };
  delete h.event.comment;
  delete h.event.issue;
  await policy().authorize(h.github, h.event, h.pr);
  h.pr.head.sha = "c".repeat(40);
  await assert.rejects(() => policy().authorize(h.github, h.event, h.pr));
});
test("clean complete review approves; low findings do not block", () => {
  assert.equal(policy().decision(clean()), "APPROVE");
  const data = clean();
  data.review.key_issues_to_review.push({ issue_header: "[BAJO] detalle" });
  assert.equal(policy().decision(data), "APPROVE");
});
for (const severity of ["CRÍTICO", "ALTO", "MEDIO", "unknown"]) {
  test(`${severity} findings request changes`, () => {
    const data = clean();
    data.review.key_issues_to_review.push({ issue_header: `[${severity}] fallo` });
    assert.equal(policy().decision(data), "REQUEST_CHANGES");
  });
}
for (const [name, mutate] of Object.entries({
  "missing output": d => { delete d.review; },
  "missing issues": d => { delete d.review.key_issues_to_review; },
  "missing coverage": d => { delete d.coverage; },
  "failed chunk": d => { d.coverage.failed_chunks = 1; },
  "skipped file": d => { d.coverage.files_not_reviewed = ["x"]; },
  "partial file": d => { d.coverage.files_partially_reviewed = ["x"]; },
  "security uncertainty": d => { d.review.security_concerns = null; },
})) {
  test(`never approves ${name}`, () => {
    const data = clean(); mutate(data);
    assert.notEqual(policy().decision(data), "APPROVE");
  });
}
