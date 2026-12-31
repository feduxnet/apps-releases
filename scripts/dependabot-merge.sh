#!/usr/bin/env bash
# Merges the open pull requests of Dependabot that raise only minor and patch
# versions and whose checks all went through. A major version, and every pull
# request this script is not sure about, stays open for a person or an agent.
#
#   scripts/dependabot-merge.sh <workflow that must have gone through> <workflow to start afterwards>…
#
# Run by .github/workflows/dependabot-merge.yml. Tried by
# scripts/dependabot-merge.test.sh.
#
# What a pull request raises is read from its commit, not from its title or
# text: Dependabot lists there every library with its step. That counts only
# if the commit is Dependabot's own and signed, and the only one.
#
# GitHub starts no workflow for what its own token merges. So the workflows of
# main are started here; one that takes the input "base" is told which commit
# main was at before.
#
# While a pull request prepares a release (it changes release.json), and until
# the merged release has its tag, nothing is merged: everything thorough would
# have to pass again, and the release would hold what its changelog does not say.
#
# This file is the same in every repository of the planner apps that has a
# .github/dependabot.yml: a change here is carried to the others.
set -euo pipefail

needed=$1
shift
repo=repos/$GITHUB_REPOSITORY

# Prints why the pull request stays open, or nothing if it can be merged.
why_not() {
  local pull=$1 number sha commits runs mergeable
  number=$(jq -r .number <<< "$pull")
  sha=$(jq -r .head.sha <<< "$pull")
  [ "$(jq -r .draft <<< "$pull")" = false ] || { echo "it is a draft"; return; }

  commits=$(gh api "$repo/pulls/$number/commits?per_page=100")
  jq -e 'length == 1 and .[0].author.login == "dependabot[bot]" and .[0].commit.verification.verified' <<< "$commits" > /dev/null ||
    { echo "it does not hold one signed commit of Dependabot's alone"; return; }
  jq -e '.[0].commit.message | split("\n")
    | (map(select(test("^- dependency-name: "))) | length) as $libraries
    | map(select(test("^  update-type: "))) as $steps
    | $libraries > 0 and ($steps | length) == $libraries
      and all($steps[]; test("^  update-type: version-update:semver-(minor|patch)$"))' <<< "$commits" > /dev/null ||
    { echo "it raises a major version, or does not say what it raises"; return; }

  # The newest run of each workflow for exactly this commit.
  runs=$(gh api "$repo/actions/runs?head_sha=$sha&per_page=100" | jq '.workflow_runs | group_by(.path) | map(max_by(.run_number))')
  jq -e --arg needed ".github/workflows/$needed" 'any(.[]; .path == $needed and .conclusion == "success")
    and all(.[]; .conclusion == "success" or .conclusion == "skipped")' <<< "$runs" > /dev/null ||
    { echo "its checks have not all gone through"; return; }

  # GitHub works out only when asked whether there is a conflict.
  for _ in 1 2 3; do
    mergeable=$(gh api "$repo/pulls/$number" | jq -r .mergeable)
    [ "$mergeable" = null ] || break
    sleep 3
  done
  [ "$mergeable" = true ] || echo "it cannot be merged: a conflict, most likely"
}

before=$(gh api "$repo/commits/main" | jq -r .sha)
merged=0
failed=0
# Every page: a stranger who opens a hundred must not hide the others.
open=$(gh api --paginate "$repo/pulls?state=open&base=main&per_page=100" | jq -s add)
# Only one of this repository or of somebody who belongs to it: a stranger's must
# not stop this.
for number in $(jq -r --arg repo "$GITHUB_REPOSITORY" \
  '.[] | select(.user.login != "dependabot[bot]" and (.head.repo.full_name == $repo
    or (.author_association | IN("OWNER", "MEMBER", "COLLABORATOR")))) | .number' <<< "$open"); do
  files=$(gh api --paginate "$repo/pulls/$number/files?per_page=100" | jq -s add)
  jq -e 'type == "array"' <<< "$files" > /dev/null || { echo "::error::GitHub does not say what #$number changes. Nothing is merged."; exit 1; }
  if jq -e 'any(.[]; .filename == "release.json")' <<< "$files" > /dev/null; then
    echo "Nothing is merged: #$number prepares a release."
    exit 0
  fi
done
if [ -f release.json ]; then
  version=$(jq -r .version release.json)
  tags=$(gh api "$repo/git/matching-refs/tags/$version")
  if ! jq -e --arg ref "refs/tags/$version" 'any(.[]; .ref == $ref)' <<< "$tags" > /dev/null; then
    echo "Nothing is merged: $version is on main and not released yet."
    exit 0
  fi
fi
pulls=$(jq -c --arg repo "$GITHUB_REPOSITORY" \
  '.[] | select(.user.login == "dependabot[bot]" and .base.ref == "main" and .head.repo.full_name == $repo)' <<< "$open")
while read -r pull; do
  [ -n "$pull" ] || continue
  name="#$(jq -r '"\(.number) (\(.title))"' <<< "$pull")"
  reason=$(why_not "$pull")
  if [ -n "$reason" ]; then
    echo "$name stays open: $reason."
  elif gh api -X PUT "$repo/pulls/$(jq -r .number <<< "$pull")/merge" -f merge_method=merge -f sha="$(jq -r .head.sha <<< "$pull")" > /dev/null; then
    echo "$name is merged."
    merged=$((merged + 1))
  else
    echo "::error::$name could not be merged: GitHub refused it. Merge it by hand."
    failed=1
  fi
done <<< "$pulls"

if [ "$merged" -gt 0 ]; then
  for workflow in "$@"; do
    inputs=()
    if grep -q '^      base:' ".github/workflows/$workflow"; then inputs=(-f "inputs[base]=$before"); fi
    gh api -X POST "$repo/actions/workflows/$workflow/dispatches" -f ref=main ${inputs[@]+"${inputs[@]}"} > /dev/null
    echo "$workflow is started for main."
  done
fi
exit $failed
