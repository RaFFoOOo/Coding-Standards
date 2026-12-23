#!/usr/bin/env bash
# scripts/ci/generic/check-pr-title.sh — a pull request's title follows Conventional Commits,
# `type(scope): description`, because a squash merge makes it the commit everyone reads later.
#
# Title: PR_TITLE when set (a mutation run), else the pull_request event's.
# Exit code: 0 = the title fits, or there is no pull request; 1 = it does not.

set -euo pipefail

TYPES='feat|fix|docs|chore|refactor|test|ci|perf|build|style|revert'

title="${PR_TITLE:-}"
if [[ -z "$title" && -n "${GITHUB_EVENT_PATH:-}" && -f "$GITHUB_EVENT_PATH" ]]; then
  title=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("pull_request",{}).get("title",""))' "$GITHUB_EVENT_PATH")
fi
if [[ -z "$title" ]]; then
  echo "check-pr-title: no pull request title (not a pull_request event) — nothing to check."
  exit 0
fi

pattern="^($TYPES)(\([^()]+\))?!?: [^ ].*"
if [[ "$title" =~ $pattern ]]; then
  echo "check-pr-title: '$title' fits."
  exit 0
fi
echo "::error::check-pr-title: '$title' is not 'type(scope): description'. Types: ${TYPES//|/, }. Tooling and dependencies are 'chore'."
exit 1
