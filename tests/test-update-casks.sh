#!/usr/bin/env bash
# Tests for scripts/update-casks.sh: a fake `gh` serves the releases, nothing goes online.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT
SHA="$(printf 'a%.0s' {1..64})"
failed=0

mkdir "${TMP}/bin"
cat >"${TMP}/bin/gh" <<'GH'
#!/usr/bin/env bash
case "$*" in
  *releases/latest) cat "${FIXTURES}/latest.json" ;;
  *) cat "${FIXTURES}/all.json" ;;
esac
GH
chmod +x "${TMP}/bin/gh"

release() { # tag prerelease digest|none
  local assets="[{\"name\":\"GiroCrab-macOS-arm64.dmg\",\"digest\":\"$3\"}]"
  [[ "$3" == none ]] && assets="[]"
  echo "{\"tag_name\":\"$1\",\"prerelease\":$2,\"draft\":false,\"assets\":${assets}}"
}

# Fresh copy of the tap at stable 1.0.0; $1 = latest release JSON, rest = beta JSON.
setup() {
  rm -rf "${TMP}/tap"
  mkdir -p "${TMP}/tap" "${TMP}/fx"
  cp -R "${ROOT}/Casks" "${ROOT}/scripts" "${ROOT}/templates" "${TMP}/tap/"
  rm -f "${TMP}/tap/Casks/girocrab@beta.rb"
  perl -pi -e 's/^  version ".*"/  version "1.0.0"/; s/^  sha256 ".*"/  sha256 "old"/' "${TMP}/tap/Casks/girocrab.rb"
  echo "$1" >"${TMP}/fx/latest.json"
  shift
  printf '%s\n' "$@" | jq -s . >"${TMP}/fx/all.json"
}

run() { # expected exit code, channel
  local rc=0
  FIXTURES="${TMP}/fx" PATH="${TMP}/bin:${PATH}" "${TMP}/tap/scripts/update-casks.sh" "$2" >/dev/null 2>&1 || rc=$?
  check "exit code" "$1" "${rc}"
}

check() { # what expected actual
  [[ "$2" == "$3" ]] && return
  echo "FAIL ${name}: $1: expected '$2', got '$3'" >&2
  failed=1
}

field() { perl -ne "print \$1 if /^\\s*$2 \"([^\"]+)\"/" "${TMP}/tap/Casks/$1.rb" 2>/dev/null || true; }
version() { check "$1 version" "$2" "$(field "$1" version)"; }
unchanged() {
  version girocrab 1.0.0
  check "sha256" old "$(field girocrab sha256)"
}

name="new stable, numeric order"
setup "$(release v1.10.0 false "sha256:${SHA}")"
run 0 stable
version girocrab 1.10.0
check "sha256" "${SHA}" "$(field girocrab sha256)"

name="replaced disk image"
setup "$(release v1.0.0 false "sha256:${SHA}")"
run 0 stable
check "sha256" "${SHA}" "$(field girocrab sha256)"

name="downgrade"
setup "$(release v0.9.9 false "sha256:${SHA}")"
run 1 stable
unchanged

name="no disk image yet"
setup "$(release v1.1.0 false none)"
run 0 stable
unchanged

name="no checksum"
setup "$(release v1.1.0 false "")"
run 1 stable
unchanged

name="hostile tag"
setup "$(release 'v1.1.0#{x}' false "sha256:${SHA}")"
run 1 stable
unchanged

name="newest beta, numeric order"
setup "$(release v1.0.0 false "sha256:${SHA}")" "$(release v1.1.0-beta.2 true "sha256:${SHA}")" \
  "$(release v1.1.0-beta.10 true "sha256:${SHA}")" "$(release v1.1.0-beta.11 true none)" \
  "$(release v0.9.0-beta.99 true "sha256:${SHA}")"
run 0 beta
version girocrab@beta 1.1.0-beta.10
unchanged

name="stable has caught up: beta removed"
release v1.1.0 false "sha256:${SHA}" >"${TMP}/fx/latest.json"
run 0 stable
run 0 beta
version girocrab@beta ""

name="beta without checksum: no half-written cask, stable still updates"
setup "$(release v1.0.1 false "sha256:${SHA}")" "$(release v1.1.0-beta.1 true "")"
run 1 beta
version girocrab@beta ""
run 0 stable
version girocrab 1.0.1

name="no betas"
setup "$(release v1.0.0 false "sha256:${SHA}")"
run 0 beta
version girocrab@beta ""

# Writes an existing beta cask with version $1 into the copy of the tap.
beta_cask() { perl -pe "s/^  version \".*\"/  version \"$1\"/" "${TMP}/tap/templates/girocrab@beta.rb.in" >"${TMP}/tap/Casks/girocrab@beta.rb"; }
stable_cask() { perl -pi -e "s/^  version \".*\"/  version \"$1\"/" "${TMP}/tap/Casks/girocrab.rb"; }

name="beta older than the stable cask in the tap (latest pointer moved back)"
setup "$(release v1.0.0 false "sha256:${SHA}")" "$(release v1.1.0-beta.1 true "sha256:${SHA}")"
stable_cask 1.2.0
run 0 beta
version girocrab@beta ""

name="stable released but not in the tap yet: beta stays"
setup "$(release v1.1.0 false none)" "$(release v1.1.0-beta.1 true "sha256:${SHA}")"
beta_cask 1.1.0-beta.1
run 0 stable
run 0 beta
version girocrab 1.0.0
version girocrab@beta 1.1.0-beta.1

name="stable released but not in the tap yet: no beta of that version is added"
setup "$(release v1.1.0 false none)" "$(release v1.1.0-beta.1 true "sha256:${SHA}")"
run 0 beta
version girocrab@beta ""

name="stable in the tap has caught up: beta goes"
beta_cask 1.1.0-beta.1

stable_cask 1.1.0
run 0 beta
version girocrab@beta ""

name="withdrawn beta: no step back to an older one"
setup "$(release v1.0.0 false "sha256:${SHA}")" "$(release v1.1.0-beta.2 true "sha256:${SHA}")"
beta_cask 1.1.0-beta.10
run 1 beta
version girocrab@beta 1.1.0-beta.10

name="all betas withdrawn: cask stays while it is newer than stable"
setup "$(release v1.0.0 false "sha256:${SHA}")"
beta_cask 1.1.0-beta.1
run 0 beta
version girocrab@beta 1.1.0-beta.1

name="newer beta replaces the old one, numeric order"
setup "$(release v1.0.0 false "sha256:${SHA}")" "$(release v1.1.0-beta.10 true "sha256:${SHA}")"
beta_cask 1.1.0-beta.9
run 0 beta
version girocrab@beta 1.1.0-beta.10

name="unknown channel"
run 1 nightly

[[ "${failed}" == 0 ]] && echo "all tests passed"
exit "${failed}"
