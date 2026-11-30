#!/usr/bin/env bash
# Print the git hash of a channel's cask file, or "removed" if there is none.
# The update workflow uses it to push exactly the cask that was verified.
set -euo pipefail

case "${1:-}" in
  stable) cask="girocrab" ;;
  beta) cask="girocrab@beta" ;;
  *)
    echo "usage: $0 stable|beta" >&2
    exit 2
    ;;
esac
file="$(cd "$(dirname "$0")/.." && pwd)/Casks/${cask}.rb"
if [[ -f "${file}" ]]
then
  git hash-object --no-filters "${file}"
else
  echo "removed"
fi
