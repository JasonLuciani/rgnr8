# Dev shop ground rules

These rules apply to every human and every AI agent working in this repo. They are
the same in every RGNR8 repo; the repo-specific notes are at the bottom.

## The flow

```
GitHub Issue (ticket) -> branch -> commits -> PR -> CI green + agent review -> human merges (squash) -> main
main -> prod: a human runs the "Release to production" workflow (manual approval)
```

1. **Every change starts from a ticket.** A GitHub Issue in this repo: feature, bug,
   task, chore. No ticket? Create one first (use the issue templates). The only
   exception is a trivial typo/doc fix, which still goes through a PR.
2. **One ticket = one branch = one PR = one agent.** Never stack two tickets on one
   branch; never have two agents writing on the same branch.
3. **Nobody commits to `main`.** Not humans, not agents. `main` only changes by
   merging a PR. Agents are blocked from committing to or pushing `main` by
   `.claude/hooks/guard-main.sh`; CI flags any commit on `main` that didn't come
   from a PR (`Guard main` workflow).
4. **Agents never merge.** Agents open PRs, review PRs, and fix review findings. A
   human clicks merge. Merge method: **squash** (one ticket = one commit on `main`).
5. **Prod deploys only through an approved release.** See "Releasing" below.

## Branches, commits, PR titles

- Branch: `<type>/<issue#>-<short-slug>`, e.g. `feat/142-invoice-export`,
  `fix/88-login-redirect`. Types: `feat fix chore docs refactor test perf ci hotfix`.
  Branches named `claude/...` (Claude Code's default) and `dependabot/...` are allowed.
- PR title = the squash commit on `main`, so it must be
  [Conventional Commits](https://www.conventionalcommits.org): `feat(scope): add invoice export`.
  Add `!` for breaking changes: `feat(api)!: drop v1 endpoints`.
- PR body: fill in the template. It must contain `Closes #<issue>` so the ticket
  closes on merge.
- Keep PRs small: aim for < ~400 changed lines (excluding lockfiles/generated
  files). If a ticket is bigger, split it into sub-tickets and land them in order.

## Claiming work (so parallel agents don't collide)

Before writing code on a ticket, an agent:
1. Checks the issue is labelled `status:ready` and not assigned/`status:in-progress`.
   If it's taken, stop and pick something else.
2. Swaps the label to `status:in-progress` and comments: which branch it's using and
   a link to its session. When the PR is ready for review: `status:in-review`.
3. Works only on its own branch. Never push to, rebase, or force-push someone
   else's branch. Need a change in another open PR? Comment on that PR instead.
4. Rebases on the latest `main` before marking the PR ready, and again if `main`
   moved and the PR conflicts. `git push --force-with-lease` on your own branch only.

Hot spots that collide between parallel branches: database migration numbering,
lockfiles, shared config. Before marking ready, rebase and re-check: if `main`
gained a migration with your number, renumber yours.

## Roles

**Builder agent** (writes the code)
- Reads the ticket and this file, claims the ticket, branches, writes code + tests.
- Runs the repo's lint/tests locally before pushing (commands at the bottom).
- Opens the PR as **draft** early; marks it **ready for review** when CI is green
  and the Definition of Done below is met.
- Responds to review comments by pushing fixes to the same branch. Doesn't argue
  with a finding silently: either fix it or reply explaining why not.

**Reviewer agent** (code review)
- Never reviews its own PR. Reviews against: correctness, tests, security
  (authz, injection, secrets, PII), migrations safety, and these rules.
- Posts findings as PR review comments (inline where possible), each marked
  `blocking` or `nit`, and ends with a verdict: **Approve / Request changes**.
  Because every agent shares one GitHub account, the verdict goes in the review
  comment body; GitHub's own "Approve" button isn't used by agents.
- Doesn't push commits to the PR it is reviewing.

**QA agent** (verification)
- Checks out the PR branch (or, once it exists, the staging deploy) and exercises
  the acceptance criteria from the ticket end to end: happy path, edge cases,
  error states. For UI, uses Playwright and attaches screenshots.
- Reports a pass/fail checklist on the PR against the ticket's acceptance
  criteria. Files new issues for anything out of scope rather than widening the PR.

**Human (merger/releaser)**
- Merges a PR when: CI green, reviewer verdict Approve with no open `blocking`
  findings, QA pass (for user-facing changes), Definition of Done met.
- Runs production releases.

## Definition of Done (a PR is mergeable when)

- [ ] Linked ticket, acceptance criteria met.
- [ ] Tests added/updated for the change; CI green.
- [ ] No secrets, tokens, or real customer data in code, tests, fixtures, or logs.
- [ ] Migrations are backward compatible (see below) and tested from empty -> head.
- [ ] Docs/README/runbooks updated if behaviour, config, or env vars changed.
      New env vars are listed in the PR body (and in `render.yaml` with `sync: false`
      for secrets).
- [ ] Reviewer verdict Approve; no open `blocking` comments.

## Databases & migrations

- **Expand/contract only.** The old code version must run against the new schema
  (deploys and rollbacks overlap). Add columns/tables first; backfill; switch code;
  drop old things in a *later* PR.
- Never edit a migration that has already been merged to `main`; write a new one.
- Destructive data changes are dry-run-by-default and idempotent.

## Secrets & config

- Secrets live only in Render env vars / GitHub Actions secrets, never in git.
  `.env` files are local-only; `.env.example` lists names, never values.
- Agents never print, echo, or paste secret values into PRs, issues, or logs.

## Releasing to production

- Merging to `main` is "done and ready to ship", not "shipped".
- A human runs **Actions -> Release to production -> Run workflow**, choosing the
  commit (default: latest `main`). The workflow refuses any commit whose CI isn't
  green, deploys that exact commit to every prod Render service, waits for each
  to go live, and tags the commit `prod-YYYYMMDD-HHMM` with release notes.
- **Rollback:** re-run the release workflow with the previous `prod-*` tag's commit,
  or use Render's "Rollback" button on the service (then fix forward via a PR).
- **Hotfix:** branch `hotfix/<issue#>-<slug>` from `main`, same PR rules (review can
  be expedited, never skipped), merge, release.

> Staging: on hold. When it exists, merges to `main` auto-deploy to staging and QA
> runs there before a prod release.

## GitHub from Claude Code sessions

Cloud agent sessions can only use GitHub's **REST** API (GraphQL is blocked), so
`gh issue create`, `gh pr create`, `gh pr view` etc. fail there. Use `gh api`:
- Claim: `gh api -X POST repos/{owner}/{repo}/issues/<n>/labels -f 'labels[]=status:in-progress'`
  (and `-X DELETE repos/{owner}/{repo}/issues/<n>/labels/status:ready`), then
  `gh api repos/{owner}/{repo}/issues/<n>/comments -f body='Claimed: branch ..., session ...'`
- Open PR: `gh api repos/{owner}/{repo}/pulls -f title='feat: ...' -f head=<branch> -f base=main -f body='Closes #<n> ...' -F draft=true`
- Ready for review: `gh api -X POST repos/{owner}/{repo}/pulls/<n>/ccr/ready_for_review`
- Review: `gh api repos/{owner}/{repo}/pulls/<n>/reviews -f event=COMMENT -f body='Verdict: Approve ...'`

## Agent etiquette

- Stay in scope. Unrelated problems you notice become new issues, not drive-by edits.
- Don't disable, skip, or weaken tests or CI to get green. If a test is wrong, say
  so in the PR and fix the test explicitly.
- Don't add dependencies without saying why in the PR body.
- When blocked on a decision that's the human's to make, ask on the issue/PR and stop.

---

## This repo: rgnr8

- **What it is:** monorepo (`packages/*`) of TypeScript (ledger) and Python (web app,
  operator console, worker) services. Read `README.md` and `DEPLOYMENT.md` first;
  `render.yaml` is the production Render blueprint.
- **Before pushing:**
  - TS: `npm ci && npm run lint:ts && npm run build && npm test`
  - Python: `ruff check packages/*/src packages/*/tests`, then `python -m pytest -q`
    inside each touched `packages/<pkg>`; mypy for `web ops qbo ocr integrations apikeys copilot`.
- **Prod services (Render, "Jason's workspace"):** `rgnr8-web`
  (acctg.rgnr8ventures.com), `rgnr8-worker` (cron), `rgnr8-ledger` (suspended:
  single-service mode runs the ledger inside `rgnr8-web`), database `rgnr8-db`.
- **Sensitive areas** (extra review care): auth/session/JWT, QuickBooks OAuth and
  token encryption (`RGNR8_SECRET_KEY`), tenant isolation / row-level security,
  ledger postings. Changes here need a reviewer agent to explicitly sign off on
  security.
