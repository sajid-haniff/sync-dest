#!/usr/bin/env bash
set -Eeuo pipefail
script=$(cd "$(dirname "$0")" && pwd)/sync.sh
root=$(mktemp -d); trap 'rm -rf "$root"' EXIT
export SOURCE_URL=$root/source.git DESTINATION_URL=$root/dest.git
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
git init -q --bare "$SOURCE_URL"
git init -q --bare "$DESTINATION_URL"
git init -q -b develop "$root/work"; cd "$root/work"
git remote add origin "$SOURCE_URL"; git remote add destination "$DESTINATION_URL"
for i in 0 1 2 3; do echo "$i" > state; git add state; git commit -qm "C$i"; C[$i]=$(git rev-parse HEAD); done
git push -q origin develop
git tag isolated; git push -q origin isolated
run(){ "$script" "$1" > "$root/log" 2>&1; }
expect(){ local want=$1 sha=$2; shift 2; local rc=0; run "$sha" || rc=$?; grep -q "OUTCOME=$want" "$root/log" || { cat "$root/log"; exit 1; }; echo "PASS $want"; }
head_dest(){ git --git-dir="$DESTINATION_URL" rev-parse refs/heads/develop; }
expect DESTINATION_MISSING "${C[0]}"
export ALLOW_BOOTSTRAP=true
expect BOOTSTRAPPED "${C[0]}"
export ALLOW_BOOTSTRAP=false
expect SYNCHRONIZED "${C[1]}"
[[ $(head_dest) == "${C[1]}" ]]
expect ALREADY_SYNCHRONIZED "${C[1]}"
expect SUPERSEDED "${C[0]}"
expect SOURCE_HISTORY_INVALID 0000000000000000000000000000000000000000
for order in '1 2 3' '1 3 2' '2 1 3' '2 3 1' '3 1 2' '3 2 1'; do
  git --git-dir="$DESTINATION_URL" update-ref refs/heads/develop "${C[0]}"
  max=0
  for n in $order; do
    if ((n>max)); then expect SYNCHRONIZED "${C[n]}"; max=$n; else expect SUPERSEDED "${C[n]}"; fi
    [[ $(head_dest) == "${C[max]}" ]]
  done
  [[ $(head_dest) == "${C[3]}" ]]
  echo "PASS permutation $order"
done
git checkout -q --detach "${C[0]}"; echo independent > state; git commit -qam independent; X=$(git rev-parse HEAD)
git push -q destination "$X:refs/heads/other"
git --git-dir="$DESTINATION_URL" update-ref refs/heads/develop "$X"
expect DIVERGED "${C[3]}"
expect SOURCE_HISTORY_INVALID "$X"
[[ $(git --git-dir="$DESTINATION_URL" rev-parse refs/heads/other) == "$X" ]]
[[ -z $(git --git-dir="$DESTINATION_URL" tag) ]]
[[ $(git --git-dir="$SOURCE_URL" rev-parse refs/heads/develop) == "${C[3]}" ]]
git --git-dir="$DESTINATION_URL" update-ref -d refs/heads/develop
expect DESTINATION_MISSING "${C[3]}"
echo 'PASS branch/tag isolation and source immutability'
