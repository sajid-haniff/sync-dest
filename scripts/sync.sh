#!/usr/bin/env bash
set -Eeuo pipefail
# Run in a fresh, full-history repository with operation-specific authentication.
S=${1:?validated commit SHA required}
: "${SOURCE_URL:?}" "${DESTINATION_URL:?}"
ref=refs/heads/develop
fail(){ echo "OUTCOME=$1" >&2; exit 1; }
[[ $S =~ ^[0-9a-f]{40}$ ]] || fail SOURCE_HISTORY_INVALID
[[ $SOURCE_URL != "$DESTINATION_URL" ]] || fail REMOTE_IDENTITY_INVALID
[[ $(git remote get-url --all origin) == "$SOURCE_URL" ]] || fail REMOTE_IDENTITY_INVALID
[[ $(git remote get-url --push --all destination) == "$DESTINATION_URL" && $(git remote get-url --all destination) == "$DESTINATION_URL" ]] || fail REMOTE_IDENTITY_INVALID
[[ $(git config --bool --get remote.destination.mirror || echo false) == false ]] || fail REMOTE_IDENTITY_INVALID
[[ $(git rev-parse --is-shallow-repository) == false ]] || fail SHALLOW_HISTORY
ancestor(){ local rc=0; git merge-base --is-ancestor "$1" "$2" || rc=$?; case $rc in 0) return 0;; 1) return 1;; *) fail ANCESTRY_ERROR;; esac; }
observe(){ local out rc=0; out=$(git ls-remote --exit-code destination "$ref") || rc=$?; case $rc in 0) [[ $out =~ ^([0-9a-f]{40})[[:space:]]refs/heads/develop$ ]] || fail REMOTE_STATE_UNKNOWN; B=${BASH_REMATCH[1]};; 2) B=;; *) fail REMOTE_STATE_UNKNOWN;; esac; }
fetch_dest(){ git fetch --no-tags destination "+$ref:refs/remotes/destination/develop" || fail REMOTE_STATE_UNKNOWN; [[ $(git rev-parse refs/remotes/destination/develop) == "$B" ]] || fail REMOTE_STATE_CHANGED; }
git fetch --no-tags origin "+$ref:refs/remotes/origin/develop" || fail REMOTE_STATE_UNKNOWN
H=$(git rev-parse refs/remotes/origin/develop)
git cat-file -e "$S^{commit}" 2>/dev/null || fail SOURCE_HISTORY_INVALID
ancestor "$S" "$H" || fail SOURCE_HISTORY_INVALID
observe
before=$B
printf 'utc=%s source=%s destination=%s validated=%s head=%s before=%s\n' "$(date -u +%FT%TZ)" "$SOURCE_URL" "$DESTINATION_URL" "$S" "$H" "${B:-absent}"
if [[ -z $B ]]; then
  [[ ${ALLOW_BOOTSTRAP:-false} == true ]] || fail DESTINATION_MISSING
  outcome=BOOTSTRAPPED
else
  fetch_dest
  ancestor "$B" "$H" || fail DIVERGED
  if [[ $B == "$S" ]]; then outcome=ALREADY_SYNCHRONIZED
  elif ancestor "$B" "$S"; then outcome=SYNCHRONIZED
  elif ancestor "$S" "$B"; then outcome=SUPERSEDED
  else fail DIVERGED; fi
fi
if [[ $outcome == BOOTSTRAPPED || $outcome == SYNCHRONIZED ]]; then
  rc=0
  git -c push.followTags=false push --no-follow-tags destination "$S:$ref" || rc=$?
  observe
  if [[ $B != "$S" ]]; then
    if ((rc)); then fail PUSH_REJECTED; else fail VERIFICATION_FAILED; fi
  fi
  if ((rc)); then echo 'Push reported failure; intended remote state independently confirmed'; fi
else
  observe
  [[ $B == "$before" ]] || fail VERIFICATION_FAILED
fi
printf 'OUTCOME=%s after=%s\n' "$outcome" "$B"
