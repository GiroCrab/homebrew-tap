#!/usr/bin/env bash
# Check that a cask's disk image contains GiroCrab signed by GiroCrab's own team.
#
#   verify-app.sh <cask token>     e.g. girocrab/tap/girocrab (downloads, checks the SHA-256)
#   verify-app.sh <file.dmg>
#
# The checksum in a cask comes from the same release as the disk image. It proves that the download
# is intact, not who built it: that is what the pinned team is for. Changing TEAM needs a review.
set -euo pipefail

TEAM="GN45Q9P2RU"
BUNDLE_ID="app.girocrab.mac"

dmg="${1:?usage: $0 <cask token>|<file.dmg>}"
if [[ "${dmg}" != *.dmg ]]
then
  brew fetch --cask "${dmg}"
  dmg="$(brew --cache --cask "${dmg}")"
fi
[[ -f "${dmg}" ]] || {
  echo "error: no disk image at ${dmg}" >&2
  exit 1
}

mnt="$(mktemp -d)"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "${mnt}" "${dmg}"
trap 'hdiutil detach -quiet "${mnt}" || true' EXIT
app="${mnt}/GiroCrab.app"
[[ -d "${app}" && ! -L "${app}" ]] || {
  echo "error: no GiroCrab.app in the disk image" >&2
  exit 1
}

# Developer ID Application certificate of this team, issued by Apple, for this bundle ID.
requirement="anchor apple generic and identifier \"${BUNDLE_ID}\""
requirement+=" and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
requirement+=" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists"
requirement+=" and certificate leaf[subject.OU] = \"${TEAM}\""
codesign --verify --deep --strict -R="${requirement}" "${app}"
xcrun stapler validate -q "${app}"
spctl --assess --type execute "${app}"
echo "ok: ${BUNDLE_ID}, team ${TEAM}, notarized"
