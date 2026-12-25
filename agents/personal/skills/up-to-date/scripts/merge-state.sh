#!/usr/bin/env bash
# Fetch the base branch and report the git state the up-to-date skill needs.
# Read-only apart from the fetch. Emits KEY=VALUE lines on stdout.
#
# Usage: merge-state.sh [base-branch]   (default: the remote's default branch)

set -uo pipefail

BASE="${1:-}"

if ! REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"; then
  echo "ERROR=not-a-git-repo"
  exit 1
fi

CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$CURRENT_BRANCH" == "HEAD" ]]; then
  echo "REPO_ROOT=$REPO_ROOT"
  echo "ERROR=detached-head"
  exit 1
fi

REMOTE="$(git config "branch.$CURRENT_BRANCH.remote" 2>/dev/null || true)"
[[ -n "$REMOTE" ]] || REMOTE="origin"
git remote get-url "$REMOTE" >/dev/null 2>&1 || REMOTE=""

# No base given: the remote's default branch, else main or master.
if [[ -z "$BASE" && -n "$REMOTE" ]]; then
  BASE="$(git symbolic-ref --quiet --short "refs/remotes/$REMOTE/HEAD" 2>/dev/null || true)"
  BASE="${BASE#"$REMOTE"/}"
  [[ -n "$BASE" ]] || BASE="$(git ls-remote --symref "$REMOTE" HEAD 2>/dev/null \
    | sed -n 's|^ref: refs/heads/\(.*\)[[:space:]]HEAD$|\1|p')"
fi
if [[ -z "$BASE" ]]; then
  BASE=main
  git rev-parse --verify --quiet refs/heads/main >/dev/null \
    || { git rev-parse --verify --quiet refs/heads/master >/dev/null && BASE=master; }
fi

FETCHED=0
if [[ -n "$REMOTE" ]] && git fetch --quiet "$REMOTE" "$BASE" 2>/dev/null; then
  FETCHED=1
fi

# Prefer the remote-tracking ref; fall back to a purely local base branch.
BASE_REF=""
if [[ -n "$REMOTE" ]] && git rev-parse --verify --quiet "$REMOTE/$BASE" >/dev/null; then
  BASE_REF="$REMOTE/$BASE"
elif git rev-parse --verify --quiet "refs/heads/$BASE" >/dev/null; then
  BASE_REF="$BASE"
fi

DIRTY_FILES="$(git status --porcelain | wc -l | tr -d ' ')"
DIRTY=0
[[ "$DIRTY_FILES" -gt 0 ]] && DIRTY=1

UPSTREAM="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)"

MERGE_IN_PROGRESS=0
git rev-parse --verify --quiet MERGE_HEAD >/dev/null && MERGE_IN_PROGRESS=1

echo "REPO_ROOT=$REPO_ROOT"
echo "CURRENT_BRANCH=$CURRENT_BRANCH"
echo "BASE=$BASE"
echo "REMOTE=$REMOTE"
echo "FETCHED=$FETCHED"
echo "BASE_REF=$BASE_REF"
echo "ON_BASE=$([[ "$CURRENT_BRANCH" == "$BASE" ]] && echo 1 || echo 0)"
echo "DIRTY=$DIRTY"
echo "DIRTY_FILES=$DIRTY_FILES"
echo "UPSTREAM=$UPSTREAM"
echo "MERGE_IN_PROGRESS=$MERGE_IN_PROGRESS"

if [[ -z "$BASE_REF" ]]; then
  echo "BASE_EXISTS=0"
  echo "BEHIND="
  echo "AHEAD="
  exit 0
fi
echo "BASE_EXISTS=1"

# left = commits in base not in HEAD (behind), right = commits in HEAD not in base (ahead)
read -r BEHIND AHEAD < <(git rev-list --left-right --count "$BASE_REF...HEAD")
echo "BEHIND=$BEHIND"
echo "AHEAD=$AHEAD"
