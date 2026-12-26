#!/usr/bin/env bash
# Builds the container image of a planner's server from the files of a
# release in this repository, for amd64 and arm64.
#
#   scripts/image.sh TAG                    build it; the one for this machine is
#                                           then here as planner-image:TAG
#   GH_TOKEN=... scripts/image.sh TAG --push    build it and publish it as
#                                           ghcr.io/feduxnet/apps-releases/PLANNER:VERSION
#
# TAG is a release's tag, like holiday-planner-v1.2.3. The binaries go into
# the image only if the release's SHA256SUMS names them, is about this very
# version, and is signed with the key in cosign.pub, which only the apps' own
# repositories hold. A release without a signature gets no image.
#
# A published version stays as it is: if the image is there, it is not built
# again. "latest" goes to the planner's newest version only.
#
# RELEASES_URL and REGISTRY name other places, for the test.
set -euo pipefail

die() { echo "image.sh: $*" >&2; exit 1; }

tag=${1:-}
push=${2:-}
[[ "$tag" =~ ^(holiday-planner|meal-planner)-(v[0-9]+\.[0-9]+\.[0-9]+)$ ]] || die "\"$tag\" is no tag like holiday-planner-v1.2.3"
planner=${BASH_REMATCH[1]}
version=${BASH_REMATCH[2]}
[ -z "$push" ] || [ "$push" = --push ] || die "unknown: $push"

here=$(cd "$(dirname "$0")/.." && pwd)
repo=feduxnet/apps-releases
url=${RELEASES_URL:-https://github.com/$repo/releases/download}/$tag
image=${REGISTRY:-ghcr.io}/$repo/$planner

point_latest() {
  local newest
  newest=$(gh api "repos/$repo/releases?per_page=100" \
    --jq '.[] | select((.draft or .prerelease) | not) | .tag_name' \
    | sed -nE "s/^$planner-(v[0-9]+\.[0-9]+\.[0-9]+)\$/\1/p" | sort -V | tail -n 1)
  if [ "$newest" = "$version" ]; then
    docker buildx imagetools create --tag "$image:latest" "$image:$version"
  else
    echo "latest stays: the newest version is $newest"
  fi
}

if [ "$push" = --push ] && docker buildx imagetools inspect "$image:$version" > /dev/null 2>&1; then
  echo "$image:$version is published already"
  point_latest
  exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/context"
fetch() { curl -fsSL --retry 3 -o "$2/$1" "$url/$1" || die "$tag holds no $1, or it could not be fetched"; }

fetch SHA256SUMS "$work"
fetch SHA256SUMS.sig "$work"
base64 -d "$work/SHA256SUMS.sig" > "$work/signature" || die "the signature of $tag cannot be read"
openssl dgst -sha256 -verify "$here/cosign.pub" -signature "$work/signature" "$work/SHA256SUMS" > /dev/null \
  || die "SHA256SUMS of $tag is not signed with the key in cosign.pub"
# The binaries' names hold no version, the packages' names do: this keeps the
# signed files of an older release from being passed off as a new one.
grep -qF "  ${planner}_${version#v}_amd64.deb" "$work/SHA256SUMS" || die "SHA256SUMS of $tag is about another version"
for arch in amd64 arm64; do
  file=$planner-linux-$arch
  fetch "$file" "$work/context"
  (cd "$work/context" && grep -E "  $file\$" "$work/SHA256SUMS" | sha256sum --check --strict) \
    || die "$file of $tag does not fit SHA256SUMS"
done

build() {
  docker buildx build --file "$here/images/$planner/Containerfile" --provenance=false \
    --label "org.opencontainers.image.source=https://github.com/$repo" \
    --label "org.opencontainers.image.version=$version" \
    --annotation "index:org.opencontainers.image.source=https://github.com/$repo" \
    "$@" "$work/context"
}

if [ "$push" = --push ]; then
  build --platform linux/amd64,linux/arm64 --tag "$image:$version" --push
  point_latest
else
  build --platform linux/amd64,linux/arm64 --output "type=oci,dest=$work/image.tar"
  # Apart from build(): one image alone cannot carry the annotation of an index.
  docker buildx build --file "$here/images/$planner/Containerfile" --provenance=false \
    --tag "planner-image:$tag" --load "$work/context"
fi
