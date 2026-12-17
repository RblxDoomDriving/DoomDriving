// Pure policy, shared by the approval workflow and offline Node tests.
const assert = require("node:assert/strict");

function latestDecision(reviews, reviewerId) {
  const decisions = reviews.filter((review) =>
    review.user?.id === reviewerId &&
    ["APPROVED", "CHANGES_REQUESTED", "DISMISSED"].includes(review.state.toUpperCase())
  );
  decisions.sort((a, b) => b.id - a.id);
  assert.ok(decisions.length > 0, "El revisor ya no tiene una decisión vigente");
  return decisions[0];
}

function assertApprovedReview(event, pr, review, permission) {
  assert.equal(event.action, "submitted", "Se requiere una revisión nueva");
  assert.equal(event.review.state, "approved", "El evento no es una aprobación");
  assert.equal(pr.state, "open", "El PR ya no está abierto");
  assert.equal(pr.draft, false, "El PR sigue en borrador");
  assert.equal(review.state.toLowerCase(), "approved", "La aprobación fue retirada");
  assert.equal(review.id, event.review.id, "La revisión no coincide con el evento");
  assert.equal(review.user.id, event.review.user.id, "El revisor no coincide");
  assert.notEqual(review.user.id, pr.user.id, "El autor no puede aprobar su propio PR");
  assert.ok(["admin", "write"].includes(permission), "El revisor necesita permiso de escritura");
  assert.match(review.commit_id, /^[a-f0-9]{40}$/, "SHA de revisión no válido");
  assert.equal(review.commit_id, event.review.commit_id, "Cambió el commit aprobado");
  assert.equal(review.commit_id, event.pull_request.head.sha, "La revisión aprobó un commit anterior");
  assert.equal(review.commit_id, pr.head.sha, "Hay commits nuevos; se necesita otra aprobación");
}

module.exports = { assertApprovedReview, latestDecision };
