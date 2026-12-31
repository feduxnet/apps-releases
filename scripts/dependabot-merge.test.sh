#!/usr/bin/env bash
# Tries scripts/dependabot-merge.sh against a made-up GitHub: a "gh" that
# answers from files and writes down what it is asked to change.
set -euo pipefail
script=$(cd "$(dirname "$0")" && pwd)/dependabot-merge.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/bin"
cat > "$tmp/bin/gh" <<'GH'
#!/usr/bin/env bash
# gh api [-X METHOD] path [-f key=value …]
shift
method=GET path='' fields='' all=''
while [ $# -gt 0 ]; do
  case $1 in
    -X) method=$2; shift 2 ;;
    -f) fields+=" $2"; shift 2 ;;
    --paginate) all=1; shift ;;
    *) path=$1; shift ;;
  esac
done
path=${path#repos/o/r/}
if [ "$method" != GET ]; then
  echo "$method $path$fields" >> "$WORLD/done"
  case $path in
    pulls/*/merge) [ ! -e "$WORLD/refuse" ] || { echo 'refused' >&2; exit 1; } ;;
  esac
  exit 0
fi
case $path in
  commits/main) echo '{"sha":"main1"}' ;;
  # Two pages, if there is a second: each is a list of its own.
  pulls\?*) cat "$WORLD/pulls"; if [ -n "$all" ] && [ -e "$WORLD/pulls2" ]; then cat "$WORLD/pulls2"; fi ;;
  pulls/7) if [ -e "$WORLD/pull7" ]; then cat "$WORLD/pull7"; else jq '.[0]' "$WORLD/pulls"; fi ;;
  pulls/[78]/files*) if [ -e "$WORLD/files" ]; then cat "$WORLD/files"; if [ -n "$all" ] && [ -e "$WORLD/files2" ]; then cat "$WORLD/files2"; fi; else echo "[]"; fi ;;
  pulls/7/commits*) cat "$WORLD/commits" ;;
  git/matching-refs/tags/v0.6.0) cat "$WORLD/tags" ;;
  actions/runs*) cat "$WORLD/runs" ;;
  *) echo "unexpected: $path" >&2; exit 1 ;;
esac
GH
chmod +x "$tmp/bin/gh"

message() { # one update-type a dependency
  printf 'Bump things\n\n---\nupdated-dependencies:\n'
  local type
  for type in "$@"; do
    printf -- '- dependency-name: a\n  dependency-version: 1.2.3\n  dependency-type: direct:production\n'
    [ "$type" = none ] || printf '  update-type: version-update:semver-%s\n' "$type"
  done
  printf '...\n\nSigned-off-by: dependabot[bot] <support@github.com>\n'
}

# A pull request that is merged; each case changes one thing in it.
world() {
  export WORLD=$tmp/world
  rm -rf "$WORLD"; mkdir "$WORLD"; : > "$WORLD/done"
  jq -n '[{number: 7, draft: false, mergeable: true, title: "Bump a", user: {login: "dependabot[bot]"},
    base: {ref: "main"}, head: {sha: "abc", repo: {full_name: "o/r"}}}]' > "$WORLD/pulls"
  commits "$(message "$@")"
  jq -n '{workflow_runs: [{name: "ci", path: ".github/workflows/ci.yml", run_number: 1, status: "completed", conclusion: "success"},
    {name: "fuzz", path: ".github/workflows/fuzz.yml", run_number: 1, status: "completed", conclusion: "success"}]}' > "$WORLD/runs"
}
commits() { jq -n --arg m "$1" '[{author: {login: "dependabot[bot]"}, commit: {message: $m, verification: {verified: true}}}]' > "$WORLD/commits"; }
change() { jq "$2" "$WORLD/$1" > "$WORLD/new" && mv "$WORLD/new" "$WORLD/$1"; }
failed=0
run() { (cd "$tmp/repo" && PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=o/r bash "$script" ci.yml ci.yml preview.yml) > "$tmp/out" 2>&1; }
expect() { # what · merged or left · exit code
  local code=0 got=left
  run || code=$?
  grep -q '^PUT pulls/7/merge .*sha=abc' "$WORLD/done" && got=merged
  if [ "$got" = "$2" ] && [ "$code" = "${3:-0}" ]; then echo "ok   $1: $got"; else
    echo "FAIL $1: $got, exit $code"; cat "$tmp/out"; failed=1
  fi
}
started() { # what · the lines expected
  if [ "$(grep dispatches "$WORLD/done" || true)" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1:"; cat "$WORLD/done"; failed=1; fi
}

mkdir -p "$tmp/repo/.github/workflows"
printf 'on:\n  workflow_dispatch:\n    inputs:\n      base:\n        type: string\n' > "$tmp/repo/.github/workflows/ci.yml"
printf 'on:\n  workflow_dispatch:\n' > "$tmp/repo/.github/workflows/preview.yml"

world patch; expect 'a patch' merged
started 'main is checked and shown afterwards' "$(printf 'POST actions/workflows/ci.yml/dispatches ref=main inputs[base]=main1\nPOST actions/workflows/preview.yml/dispatches ref=main')"
world minor; expect 'a minor version' merged
world minor patch; expect 'several, none major' merged
world major; expect 'a major version' left; started 'nothing merged, nothing started' ''
world patch major; expect 'one major among several' left
world none; expect 'a step that is not named' left
world patch none; expect 'one step among several not named' left
world patch; commits 'Bump a from 1.0.0 to 1.0.1'; expect 'no list of what changed' left
world patch; change pulls '.[0].user.login = "somebody"'; expect 'a pull request of somebody else' left
world patch; change pulls '.[0].head.repo.full_name = "x/r"'; expect 'a pull request from a fork' left
world patch; change pulls '.[0].base.ref = "other"'; expect 'a pull request into another branch' left
world patch; change pulls '.[0].draft = true'; expect 'a draft' left
world patch; change pulls '.[0].mergeable = false'; expect 'a conflict' left
world patch; change commits '. + [.[0] | .author.login = "somebody"]'; expect 'a commit of somebody else in it' left
world patch; change commits '.[0].commit.verification.verified = false'; expect 'a commit without a signature' left
world patch; change commits '.[0].author = null'; expect 'a commit of nobody' left
world patch; change commits '. + [.[0]]'; expect 'more than one commit' left
world patch; change runs '.workflow_runs[0].conclusion = "failure"'; expect 'checks failed' left
world patch; change runs '.workflow_runs[1].conclusion = "failure"'; expect 'another workflow failed' left
world patch; change runs '.workflow_runs[1] |= (.status = "in_progress" | .conclusion = null)'; expect 'another workflow still running' left
world patch; change runs '.workflow_runs = []'; expect 'no checks at all' left
world patch; change runs 'del(.workflow_runs[0])'; expect 'the checks that count did not run' left
world patch; change runs '.workflow_runs[0].conclusion = "skipped"'; expect 'the checks that count were skipped' left
world patch; change runs '.workflow_runs[1].conclusion = "skipped"'; expect 'another workflow skipped' merged
world patch; change runs '.workflow_runs += [.workflow_runs[0] | .run_number = 0 | .conclusion = "cancelled"]'; expect 'an older run of the same checks cancelled' merged
release() { change pulls '. + [{number: 8, draft: true, title: "Release v0.6.0", user: {login: "somebody"}, base: {ref: "main"}, head: {sha: "def", repo: {full_name: "o/r"}}}]'; echo "[{\"filename\": \"$1\"}]" > "$WORLD/files"; }
world patch; release release.json; expect 'a release is being prepared' left; started 'a release is being prepared, nothing started' ''
world patch; release release.json; change pulls '.[1].head.repo.full_name = "x/r"'; expect 'a fork says it prepares a release' merged
world patch; release release.json; change pulls '.[1].head.repo = null'; expect 'a fork that is gone says so' merged
world patch; release release.json; change pulls '.[1] |= (.head.repo.full_name = "x/r" | .author_association = "COLLABORATOR")'; expect 'a release from the fork of a collaborator' left
world patch; release release.json; jq '.[1:]' "$WORLD/pulls" > "$WORLD/pulls2"; change pulls '.[:1]'; expect 'a release on the second page' left
world patch; mv "$WORLD/pulls" "$WORLD/pulls2"; echo '[]' > "$WORLD/pulls"; jq '.[0]' "$WORLD/pulls2" > "$WORLD/pull7"; expect 'one of Dependabot on the second page' merged
world patch; release release.json; mv "$WORLD/files" "$WORLD/files2"; echo '[{"filename": "web/a.ts"}]' > "$WORLD/files"; expect 'a release whose file is on the second page' left
world patch; release release.json; echo '[{"filename": "web/a.ts"}]' > "$WORLD/files2"; expect 'a release whose file is on the first of two pages' left
world patch; release release.json; : > "$WORLD/files"; expect 'no answer on what a pull request changes' left 1
world patch; release web/a.ts; expect 'somebody else changes something' merged
echo '{"version": "v0.6.0"}' > "$tmp/repo/release.json"
world patch; echo '[{"ref": "refs/tags/v0.6.01"}]' > "$WORLD/tags"; expect 'a release is merged and has no tag yet' left
world patch; echo '[{"ref": "refs/tags/v0.6.0"}]' > "$WORLD/tags"; expect 'the newest release is out' merged
rm "$tmp/repo/release.json"
world patch; touch "$WORLD/refuse"; expect 'GitHub refuses the merge' merged 1; started 'refused, nothing started' ''
exit $failed
