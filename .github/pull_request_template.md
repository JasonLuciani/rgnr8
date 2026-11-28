<!-- PR title must be Conventional Commits: feat(scope): ..., fix: ..., chore: ... -->

Closes #<!-- issue number (required) -->

## What & why
<!-- One or two sentences: what changes and why. -->

## How it was tested
<!-- Commands run, tests added, manual/QA steps, screenshots for UI. -->

## Risk & rollout
- Migrations: <!-- none / yes (expand/contract? backward compatible?) -->
- New/changed env vars: <!-- none / list them (never values) -->
- Rollback: <!-- "revert + re-release" is fine for most changes -->

## Checklist (Definition of Done, see CLAUDE.md)
- [ ] Linked ticket; acceptance criteria met
- [ ] Tests added/updated; CI green
- [ ] No secrets or real customer data in code, tests, fixtures, or logs
- [ ] Docs / runbooks / `render.yaml` updated if config or behaviour changed
- [ ] Rebased on latest `main`; migration numbers don't collide

<!-- Agents: say which session built this (link) so reviewers can find context. -->
