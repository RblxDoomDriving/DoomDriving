const assert = require("node:assert/strict");
const { test } = require("node:test");
const { assertApprovedReview, latestDecision } = require("./approval-policy.cjs");

function inputs() {
  const sha = "a".repeat(40);
  return {
    event: {
      action: "submitted",
      review: { id: 7, state: "approved", commit_id: sha, user: { id: 2 } },
      pull_request: { head: { sha } },
    },
    pr: { state: "open", draft: false, user: { id: 1 }, head: { sha } },
    review: { id: 7, state: "APPROVED", commit_id: sha, user: { id: 2 } },
    permission: "write",
  };
}

function check(input) {
  return assertApprovedReview(input.event, input.pr, input.review, input.permission);
}

test("acepta una aprobación del commit vigente por un colaborador", () => {
  assert.doesNotThrow(() => check(inputs()));
});

const invalid = {
  comentario: (v) => { v.event.review.state = "commented"; },
  rechazo: (v) => { v.review.state = "CHANGES_REQUESTED"; },
  retirada: (v) => { v.review.state = "DISMISSED"; },
  "commit nuevo durante la ejecución": (v) => { v.pr.head.sha = "b".repeat(40); },
  "aprobación antigua en el evento": (v) => { v.event.pull_request.head.sha = "b".repeat(40); },
  "PR cerrado": (v) => { v.pr.state = "closed"; },
  borrador: (v) => { v.pr.draft = true; },
  autoaprobación: (v) => { v.review.user.id = v.pr.user.id; v.event.review.user.id = v.pr.user.id; },
  "solo lectura": (v) => { v.permission = "read"; },
  "revisor diferente": (v) => { v.review.user.id = 3; },
  "revisión diferente": (v) => { v.review.id = 8; },
  "SHA no válido": (v) => { v.review.commit_id = "not-a-sha"; },
  "evento no solicitado": (v) => { v.event.action = "dismissed"; },
};

for (const [name, mutate] of Object.entries(invalid)) {
  test(`rechaza ${name}`, () => {
    const input = inputs();
    mutate(input);
    assert.throws(() => check(input));
  });
}

test("un comentario posterior no reemplaza una aprobación", () => {
  const { review } = inputs();
  const comment = { ...review, id: 8, state: "COMMENTED" };
  assert.equal(latestDecision([comment, review], 2), review);
});

test("una solicitud de cambios posterior invalida la aprobación anterior", () => {
  const input = inputs();
  const rejection = { ...input.review, id: 9, state: "CHANGES_REQUESTED" };
  input.review = latestDecision([input.review, rejection], 2);
  assert.throws(() => check(input));
});

test("ignora reviews antiguas de usuarios eliminados", () => {
  const { review } = inputs();
  assert.equal(latestDecision([{ ...review, id: 8, user: null }, review], 2), review);
});

test("no usa la aprobación de otro revisor", () => {
  const { review } = inputs();
  assert.throws(() => latestDecision([review], 99));
});
