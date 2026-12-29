# Developing Oust

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make run          # build and open a debug version
make test         # the tests; they use temporary folders, and the Trash for a moment
make release      # universal .dmg and .zip with SHA-256 sums, in build/out
make screenshots  # draw every window with sample data
```

`Oust.xcodeproj` is generated from `project.yml` and not in Git. Run `make project` after adding or removing files.

To see what Oust would find for an app without touching anything, use a debug build. Without a path it goes through all installed apps:

```sh
build/debug/Build/Products/Debug/Oust.app/Contents/MacOS/Oust --scan "/Applications/Some App.app"
```

## Architecture

| Path | Contents |
|---|---|
| `Oust/App` | Start, menus, windows, and `AppModel`, which holds the state |
| `Oust/DesignSystem` | Colors for light and dark, type, motion, controls, the window spring |
| `Oust/Localization` | English and Simplified Chinese texts |
| `Oust/Services/Core` | Finding, checking and moving files; no user interface, covered by the tests |
| `Oust/Services` | Settings, login item, updates, sound and flash |
| `Oust/Views` | The windows |

- `NameMatcher` decides whether a file belongs to an app. It compares whole names, never parts.
- `SafetyGuard` checks every file again right before it moves, and does not rely on the scanner.
- `TrashService` is the only code that moves files. Nothing in Oust may delete one.

Texts go through `tr("key")`. A test fails if a key is missing in either language. Colors come from `Theme`, never from a view.

The icons, disk image background and sound are made by `make assets`.

## Releasing

```sh
scripts/version.sh 0.2.0
git commit -am "Release 0.2.0" && git tag v0.2.0
git push origin main v0.2.0
```

Pushing a `v*` tag builds the installers, creates a GitHub Release with `SHA256SUMS.txt`, and commits the new version and checksum to `Casks/oust.rb`. The release notes come from `.github/release-notes/v0.2.0.md`, or from GitHub if there is no such file. To redo the cask by hand, run `scripts/update-cask.sh 0.2.0`.

Releases are signed ad hoc. To sign with a Developer ID and notarize, add the repository secrets `APPLE_CERTIFICATE` (a base64 `.p12`), `APPLE_CERTIFICATE_PASSWORD`, `APPLE_SIGNING_IDENTITY`, `APPLE_ID`, `APPLE_PASSWORD` and `APPLE_TEAM_ID`.
