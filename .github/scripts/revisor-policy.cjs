const assert = require("node:assert/strict");

async function authorize(github, event, pr) {
  const fullName = event.repository.full_name;
  const [owner, repo] = fullName.split("/");
  const params = { owner, repo, pull_number: pr.number };
  assert.equal(pr.state, "open", "El PR ya no está abierto");
  assert.equal(pr.draft, false, "El PR sigue en borrador");
  assert.equal(pr.head.repo?.full_name, fullName, "No se aceptan forks");
  assert.equal(pr.base.repo.full_name, fullName);
  assert.match(pr.head.sha, /^[a-f0-9]{40}$/);
  assert.match(pr.base.sha, /^[a-f0-9]{40}$/);
  const command = !!event.comment;
  if (command) {
    assert.equal(event.action, "created");
    assert.ok(event.issue?.pull_request, "Solo comentarios de PR");
    assert.equal(event.issue.number, pr.number);
    assert.equal(event.comment.body.trim(), "/revisor", "Comando no permitido");
  } else {
    assert.equal(event.action, "submitted");
    assert.equal(event.review.state, "approved");
    assert.equal(event.review.commit_id, event.pull_request.head.sha);
    assert.equal(event.review.commit_id, pr.head.sha, "Hay commits nuevos; aprueba de nuevo");
  }
  const requester = command ? event.comment.user : event.review.user;
  assert.equal(requester.type, "User", "No se aceptan bots");
  const canWrite = async (user) => {
    const { data } = await github.rest.repos.getCollaboratorPermissionLevel({
      owner, repo, username: user.login,
    });
    return ["admin", "write"].includes(data.permission);
  };
  assert.ok(await canWrite(requester), "El solicitante necesita permiso de escritura");
  const reviews = await github.paginate(github.rest.pulls.listReviews, { ...params, per_page: 100 });
  const latest = new Map();
  for (const review of [...reviews].sort((a, b) => b.id - a.id)) {
    if (review.user?.id == null) continue; // Las cuentas eliminadas no autorizan ni bloquean.
    if (["APPROVED", "CHANGES_REQUESTED", "DISMISSED"].includes(review.state.toUpperCase()) &&
        !latest.has(review.user.id)) latest.set(review.user.id, review);
  }
  if (!command) {
    const review = latest.get(requester.id);
    assert.ok(review, "No hay aprobación vigente");
    assert.equal(review.id, event.review.id, "La revisión fue reemplazada");
    assert.equal(review.state.toUpperCase(), "APPROVED", "La aprobación fue retirada");
    assert.equal(review.commit_id, event.review.commit_id);
    assert.notEqual(requester.id, pr.user.id, "El autor no puede aprobar su PR");
    return review;
  }
  let timeline;
  for (const review of latest.values()) {
    if (review.user.type !== "User" || review.user.id === pr.user.id) continue;
    const state = review.state.toUpperCase();
    if (!["APPROVED", "DISMISSED"].includes(state) || !await canWrite(review.user)) continue;
    if (state === "APPROVED") return review;
    // DISMISSED no conserva el estado original en listReviews. Solo la evidencia
    // de GitHub (no el mensaje editable ni el actor) permite recuperar la autorización.
    timeline ??= await github.paginate(github.rest.issues.listEventsForTimeline, {
      owner, repo, issue_number: pr.number, per_page: 100,
    });
    const dismissals = timeline.filter(item =>
      item.event === "review_dismissed" && item.dismissed_review?.review_id === review.id
    );
    if (dismissals.length !== 1) continue; // Evidencia ausente o ambigua: fallar cerrado.
    const dismissal = dismissals[0].dismissed_review;
    if (dismissal.state !== "approved" ||
        !/^[a-f0-9]{40}$/.test(dismissal.dismissal_commit_id || "") ||
        !/^[a-f0-9]{40}$/.test(review.commit_id || "")) continue;
    // Un push que reescriba el historial no hereda autorización de otra línea.
    const { data: introduced } = await github.rest.repos.compareCommitsWithBasehead({
      owner, repo, basehead: `${review.commit_id}...${dismissal.dismissal_commit_id}`,
    });
    if (introduced.status !== "ahead") continue;
    const { data: current } = await github.rest.repos.compareCommitsWithBasehead({
      owner, repo, basehead: `${dismissal.dismissal_commit_id}...${pr.head.sha}`,
    });
    if (["ahead", "identical"].includes(current.status)) return review;
  }
  throw new Error("Se requiere una aprobación humana vigente o descartada automáticamente por commits verificables; no se aceptan retiradas manuales");
}

function decision(data) {
  const review = data?.review;
  if (!Array.isArray(review?.key_issues_to_review)) return "COMMENT";
  // Unknown severities also block: a malformed finding must never look clean.
  if (review.key_issues_to_review.some(issue =>
    typeof issue?.issue_header !== "string" || !/^\[BAJO\]\s+\S/.test(issue.issue_header)
  )) return "REQUEST_CHANGES";
  if (typeof review.security_concerns !== "string") return "COMMENT";
  if (review.security_concerns.trim() !== "No") return "REQUEST_CHANGES";
  const coverage = data.coverage;
  if (!coverage || !Number.isInteger(coverage.total_chunks) || coverage.total_chunks < 1 ||
      coverage.failed_chunks !== 0 ||
      !Array.isArray(coverage.files_not_reviewed) || coverage.files_not_reviewed.length ||
      !Array.isArray(coverage.files_partially_reviewed) || coverage.files_partially_reviewed.length) {
    return "COMMENT";
  }
  return "APPROVE";
}

module.exports = { authorize, decision };
