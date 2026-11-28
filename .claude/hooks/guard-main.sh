#!/usr/bin/env bash
# PreToolUse hook (Bash): keep Claude agents off `main`.
#
# Why: every change goes ticket -> branch -> PR -> human merge. GitHub can't
# enforce that on every repo we run (private repos on the Free plan have no
# branch protection), so agents enforce it on themselves here.
#
# Blocks (exit 2 = the tool call is refused and this message goes to the agent):
#   - `git push` that targets main/master (e.g. `git push origin main`, `HEAD:main`)
#   - `git push` with no explicit refspec while the current branch is main/master
#   - `git commit` while the current branch is main/master
#   - `git push --force` / `-f` without `--force-with-lease`
#   - `gh pr merge` (agents never merge; a human does)
#
# Humans are unaffected: this only runs inside Claude Code. To bypass on purpose
# (e.g. an emergency the human ordered), the human runs the command themselves.

payload=$(cat)

# Pull the command string out of the hook JSON without needing jq/python.
cmd=$(printf '%s' "$payload" | tr '\n' ' ' | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\(\([^"\\]\|\\.\)*\)".*/\1/p')
[ -z "$cmd" ] && exit 0

deny() {
  echo "BLOCKED by dev-shop ground rules (see CLAUDE.md): $1" >&2
  echo "Work on a feature branch (e.g. feat/123-short-name), push it, and open a PR. A human merges." >&2
  exit 2
}

current_branch=$(git branch --show-current 2>/dev/null)
on_main=0
case "$current_branch" in main|master) on_main=1 ;; esac

if printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])gh[[:space:]]+pr[[:space:]]+merge'; then
  deny "agents do not merge PRs."
fi

if printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push'; then
  push_part=$(printf '%s' "$cmd" | sed -E 's/.*git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push//')
  if printf '%s' "$push_part" | grep -Eq '(^|[[:space:]:+])(main|master)([[:space:]]|$|;|&)'; then
    deny "pushing to main/master."
  fi
  if printf '%s' "$push_part" | grep -Eq '(^|[[:space:]])(-f|--force)([[:space:]]|$)'; then
    deny "plain force-push. Use --force-with-lease, and only on your own branch."
  fi
  # No refspec given -> pushes the current branch.
  refspecs=$(printf '%s' "$push_part" | sed -E 's/[;&|].*//' | tr ' ' '\n' | grep -v '^-' | grep -v '^$' | wc -l)
  if [ "$on_main" = 1 ] && { [ "$refspecs" -le 1 ] || printf '%s' "$push_part" | grep -Eq '(^|[[:space:]])HEAD([[:space:]]|$)'; }; then
    deny "pushing while checked out on $current_branch."
  fi
fi

if [ "$on_main" = 1 ] && printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit'; then
  deny "committing on $current_branch. Create a branch first: git switch -c feat/<ticket>-<slug>"
fi

exit 0
