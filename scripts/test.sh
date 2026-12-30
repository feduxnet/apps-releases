#!/usr/bin/env bash
# Tries scripts/image.sh with the newest published release of each planner:
# the image is built, starts with the settings of the apps' Quadlets and
# answers its health check. And a release with a changed file, without a
# signature or with an older version's files gets no image. Publishes nothing.
#
#   GH_TOKEN=... scripts/test.sh
#
# Needs docker with a buildx builder that can write OCI archives.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "FAIL: $*" >&2; exit 1; }
tmp=$(mktemp -d)
box=planner-image-test-$$
trap 'docker rm -f "$box" > /dev/null 2>&1 || true; docker volume rm -f "$box" > /dev/null 2>&1 || true; rm -rf "$tmp"' EXIT

refused() { # refused TAG WORDS: image.sh must stop, and say WORDS
  if RELEASES_URL="file://$tmp" scripts/image.sh "$1" > "$tmp/out" 2>&1; then fail "$1 was built, although: $2"; fi
  grep -q "$2" "$tmp/out" || fail "$1 was refused for another reason than \"$2\": $(cat "$tmp/out")"
}

for planner in holiday-planner meal-planner; do
  tag=$(gh api "repos/feduxnet/apps-releases/releases?per_page=100" \
    --jq '.[] | select((.draft or .prerelease) | not) | .tag_name' | grep -E "^$planner-v[0-9.]+$" | sort -V | tail -n 1)
  [ -n "$tag" ] || fail "no release of $planner"

  scripts/image.sh "$tag"
  [ "$(docker image inspect --format '{{.Config.User}}' "planner-image:$tag")" = 65532:65532 ] || fail "$tag does not run as 65532"
  # With a data folder, as at home, and so that writing to /data is tried too.
  # The settings are in the server's own file there, written by its own command.
  locked=(--read-only --cap-drop=all --security-opt=no-new-privileges -v "$box:/data")
  docker run --rm "${locked[@]}" "planner-image:$tag" settings set insecure-http=on public-address=planner.example.org:8443
  docker run -d --name "$box" "${locked[@]}" "planner-image:$tag" > /dev/null
  for i in $(seq 30); do
    if docker exec "$box" "/$planner" healthcheck > /dev/null 2>&1; then break; fi
    [ "$i" -lt 30 ] || { docker logs "$box" >&2; fail "$tag does not answer its health check"; }
    sleep 1
  done
  docker rm -f "$box" > /dev/null
  docker volume rm "$box" > /dev/null
  echo "ok: $tag starts and answers"

  mkdir "$tmp/$tag"
  for file in SHA256SUMS SHA256SUMS.sig "$planner-linux-amd64" "$planner-linux-arm64"; do
    curl -fsSL -o "$tmp/$tag/$file" "https://github.com/feduxnet/apps-releases/releases/download/$tag/$file"
  done
  cp -r "$tmp/$tag" "$tmp/$planner-v999.0.0"
  refused "$planner-v999.0.0" "is about another version"
  echo x >> "$tmp/$tag/$planner-linux-arm64"
  refused "$tag" "does not fit SHA256SUMS"
  echo "0000  something-else" >> "$tmp/$tag/SHA256SUMS"
  refused "$tag" "is not signed with the key"
  rm "$tmp/$tag/SHA256SUMS.sig"
  refused "$tag" "holds no SHA256SUMS.sig"
  echo "ok: $planner refuses files that were changed"
done
refused "holiday-planner-latest" "is no tag like"
echo "all passed"
