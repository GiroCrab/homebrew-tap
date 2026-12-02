# GiroCrab Homebrew Tap

Official Homebrew tap for [GiroCrab](https://github.com/GiroCrab/GiroCrab)
(macOS 15 Sequoia or later, Apple Silicon). Other platforms: see the main repository.

## Installation

```bash
brew tap girocrab/tap
brew trust girocrab/tap
brew install --cask girocrab/tap/girocrab
```

| Cask | Channel |
|---|---|
| `girocrab` | stable releases |
| `girocrab@beta` | beta releases; only available while a beta is newer than stable |
| `girocrab@nightly` | rolling nightly build; can be older than stable, check its [date](https://github.com/GiroCrab/GiroCrab/releases/tag/nightly) |

All three install the same `GiroCrab.app` and use the same vault. To change the channel, back up
the vault, then uninstall one cask (without `--zap`) and install the other. Do not switch to an
older build: it may be unable to open a vault that a newer build has already migrated.

## Updating

GiroCrab updates itself. To update it through Homebrew instead (`--greedy` also covers Homebrew
versions that skip self-updating apps):

```bash
brew update
brew upgrade --cask --greedy girocrab/tap/girocrab
```

When the stable cask in this tap has caught up with a beta, `girocrab@beta` disappears from this tap. The installed app
keeps updating itself. To go back to the stable cask (the vault stays in place):

```bash
brew uninstall --cask girocrab@beta
brew install --cask girocrab/tap/girocrab
```

## Switching from the old tap address

If you once ran `brew tap girocrab/tap https://github.com/GiroCrab/GiroCrab`, the tap still points
to the main repository, whose casks are no longer updated. A plain `brew tap girocrab/tap` does
not change that. Run once:

```bash
brew tap --custom-remote girocrab/tap https://github.com/GiroCrab/homebrew-tap
brew trust girocrab/tap
brew update
brew upgrade --cask --greedy girocrab/tap/girocrab
```

The app does not have to be uninstalled and the vault is not touched.

## Uninstalling

`brew uninstall --cask girocrab` keeps the vault in `~/Library/Application Support/GiroCrab`.
With `--zap` the vault is moved to the Trash as well.

## Maintenance

[`update-casks.yml`](.github/workflows/update-casks.yml) checks the published releases every hour,
separately for stable and beta. Before it pushes, the audit must pass and
[`verify-app.sh`](scripts/verify-app.sh) must confirm that the app is notarized and signed by
GiroCrab's own Developer ID team. Run it by hand under *Actions* to skip the wait. Everything else
in a cask is edited by hand.

If a release needs a newer macOS, its audit stops the update until `depends_on macos:` is raised.
The audit also rejects a minimum above the app's own, so raise it per channel, in the same commit as
the first release of that channel that needs it:

- stable: raise it in `Casks/girocrab.rb`, run `scripts/update-casks.sh stable`, commit both
- beta: raise it in `templates/girocrab@beta.rb.in`, run `scripts/update-casks.sh beta`, commit both
- nightly: raise it in `Casks/girocrab@nightly.rb` once the nightly needs it

A beta that needs a newer macOS first therefore leaves the stable cask as it is.

To take back a faulty release, disable *Update casks* under *Actions* first, then cancel its active
runs and wait until they have ended: a run in progress could still push. Only then revert the cask;
after a mere revert the next run would publish that release again. Enable the workflow once a newer,
good release is out. A withdrawn beta stays in the tap until stable has caught up or someone removes
`Casks/girocrab@beta.rb` by hand (with the workflow disabled).
