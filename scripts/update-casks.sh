#!/usr/bin/env bash
# Bring the casks in line with the published GitHub releases of GiroCrab/GiroCrab.
#
#   stable   Casks/girocrab.rb       <- latest stable release
#   beta     Casks/girocrab@beta.rb  <- newest beta, only while it is newer than stable.
#            The cask is created from templates/ and removed again once stable has caught up,
#            so `girocrab@beta` can never install something older than stable.
#   nightly  version :latest, nothing to update
#
# Only edits files; never commits or pushes. Needs gh, jq and perl.
set -euo pipefail

REPO="GiroCrab/GiroCrab"
ASSET="GiroCrab-macOS-arm64.dmg"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STABLE="${ROOT}/Casks/girocrab.rb"
BETA="${ROOT}/Casks/girocrab@beta.rb"

die() {
  echo "error: $*" >&2
  exit 1
}

# True if X.Y.Z in $1 is greater than X.Y.Z in $2 (any suffix is ignored).
newer() {
  jq -en --arg a "${1%%-*}" --arg b "${2%%-*}" \
    '($a | split(".") | map(tonumber)) > ($b | split(".") | map(tonumber))' >/dev/null
}

cask_version() { perl -ne 'print $1 if /^\s*version "([^"]+)"/' "$1"; }

# SHA-256 of the disk image in the release JSON $1; empty if it has no disk image (yet).
digest() {
  jq -r --arg n "${ASSET}" \
    '[.assets[] | select(.name == $n) | .digest // ""][0] // "" | ltrimstr("sha256:")' <<<"$1"
}

write_cask() { # file version sha
  [[ "$3" =~ ^[0-9a-f]{64}$ ]] || die "no usable SHA-256 for $2"
  VERSION="$2" SHA="$3" perl -0pi -e '
    s/^(\s*version\s+)"[^"]*"/$1"$ENV{VERSION}"/m or die "no version line\n";
    s/^(\s*sha256\s+)"[^"]*"/$1"$ENV{SHA}"/m or die "no sha256 line\n";
  ' "$1"
  echo "$(basename "$1"): $2"
}

release="$(gh api "repos/${REPO}/releases/latest")"
tag="$(jq -r .tag_name <<<"${release}")"
[[ "${tag}" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "unexpected stable tag '${tag}'"
stable="${tag#v}"
current="$(cask_version "${STABLE}")"
if newer "${current}" "${stable}"; then die "cask has ${current}, refusing to go back to ${stable}"; fi

sha="$(digest "${release}")"
# Same version with another checksum: the disk image was replaced after publishing.
write_cask "${STABLE}" "${stable}" "${sha}"

# Newest beta that has a disk image: sort by X.Y.Z, then by beta number.
beta_release="$(gh api --paginate "repos/${REPO}/releases?per_page=100" | jq -cs --arg n "${ASSET}" '
  [.[][] | select(.prerelease and (.draft | not))
         | select(.tag_name | test("^v[0-9]+\\.[0-9]+\\.[0-9]+-beta\\.[0-9]+$"))
         | select(any(.assets[]; .name == $n))]
  | sort_by(.tag_name | [scan("[0-9]+") | tonumber]) | last // empty')"
if [[ -n "${beta_release}" ]]
then
  beta="$(jq -r '.tag_name | ltrimstr("v")' <<<"${beta_release}")"
  if newer "${beta}" "${stable}"
  then
    cp "${ROOT}/templates/girocrab@beta.rb.in" "${BETA}"
    write_cask "${BETA}" "${beta}" "$(digest "${beta_release}")"
    exit 0
  fi
fi
rm -f "${BETA}"
echo "girocrab@beta: no beta newer than stable ${stable}"
