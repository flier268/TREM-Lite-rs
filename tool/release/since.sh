#!/usr/bin/env bash
# The tag that the next snapshot is compared with: the last tag before HEAD that
# users got. A snapshot whose build failed keeps its tag and stays a draft, so
# its changes are news until a later snapshot is published.
#
# With --release, the release before <label>, whatever snapshots came between.
#
# With no such tag, the commit this repository was forked at.
#
# release.yml and ci.yml both ask this, so that exactly one of them builds a push,
# and notes.sh starts a snapshot's note here.
#
# Usage:  tool/release/since.sh [--release <label>]
set -euo pipefail

# A fork does not bring the tags along. What came before was released by
# ExpTechTW/TREM-Lite, and its older commits have entries without the
# `Platform:` that notes.sh insists on.
readonly FORKED_AT=9889dec

if [ "${1:-}" = "--release" ]; then
  label="${2:?label required}"
  tag="$(git tag --list 'v[0-9]*' --sort=-v:refname | grep -vFx "v$label" | head -n 1 || true)"
  printf '%s\n' "${tag:-$FORKED_AT}"
  exit 0
fi

readonly repo_slug="${GITHUB_REPOSITORY:-ExpTechTW/TREM-Lite}"
readonly token="${GITHUB_TOKEN:-${GH_TOKEN:-}}"

# GitHub finds a release by its tag only once it is published; a draft is a 404
# for every token.
published() { # <tag>
  local status
  status="$(curl -sS --retry 3 --max-time 15 -o /dev/null -w '%{http_code}' \
    -H 'Accept: application/vnd.github+json' \
    ${token:+-H "Authorization: Bearer $token"} \
    "https://api.github.com/repos/$repo_slug/releases/tags/$1")" || status="no answer"
  case "$status" in
  200) return 0 ;;
  404) return 1 ;;
  esac
  printf 'since.sh: cannot tell whether %s is published (GitHub: %s)\n' "$1" "$status" >&2
  exit 1
}

tag="$(git describe --tags --abbrev=0 HEAD^ 2>/dev/null || true)"
while [[ "$tag" =~ ^[0-9]{2}w[0-9]+[a-z]+$ ]] && ! published "$tag"; do
  tag="$(git describe --tags --abbrev=0 "$tag^" 2>/dev/null || true)"
done
printf '%s\n' "${tag:-$FORKED_AT}"
