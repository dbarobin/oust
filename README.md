<div align="center">

<img src="assets/logo/oust-1024.png" width="128" alt="">

# Oust

**Out goes the app, and all it left behind.**

[Download](#install) · [Sponsor](https://github.com/sponsors/dbarobin) · [Donate](https://ko-fi.com/robinwen) · [简体中文](README_cn.md)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/review-en-dark.png">
  <img src="assets/screenshots/review-en-light.png" width="540" alt="Oust's window: an app with its caches, preferences and other files, ticked and ready to go to the Trash">
</picture>

</div>

Dragging an app to the Trash leaves its caches, preferences and containers in your Library. Drop the app on Oust instead. It finds those files, shows you each one with its size, and moves what you tick to the Trash.

It is free, open source and native: SwiftUI and AppKit, a few megabytes, no third-party code.

## What it does

- **Drop Zone.** Drop one app or several, or click to choose them. The window unfolds into a list of everything that belongs to them.
- **Hit List.** All installed apps, with search, sorted by name, size or last use.
- **Put Back.** Changed your mind? One click returns every file to where it was.
- **Running apps.** Oust offers to quit an app before removing it.
- **Light and dark, English and 简体中文**, following the system or set by you. Changes apply at once.

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/drop-en-dark.png">
  <img src="assets/screenshots/drop-en-light.png" width="360" alt="The Drop Zone">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/list-en-dark.png">
  <img src="assets/screenshots/list-en-light.png" width="360" alt="The Hit List">
</picture>
</div>

## Install

Oust needs macOS 14 or later and runs on Apple silicon and Intel. Download `Oust-x.y.z.dmg` from the [latest release](https://github.com/dbarobin/oust/releases/latest), or use Homebrew:

```sh
brew tap dbarobin/oust https://github.com/dbarobin/oust
brew install --cask dbarobin/oust/oust
```

To update, run `brew upgrade --cask oust`.

**First launch.** Oust is not yet signed with a paid developer certificate, so macOS may stop it once. Open System Settings → Privacy & Security and choose **Open Anyway**.

## How it stays safe

- **Nothing is deleted.** Files only ever move to the Trash.
- **Whole names only.** A file must match the app's identifier or its full name. "Go" never finds "Google", and `com.google.Chrome` never finds Chrome Canary.
- **Shared files stay unticked.** If another installed app uses a file too, Oust says which one and leaves the choice to you. The same goes for very short names.
- **macOS is off limits.** Apps that are part of the system cannot be removed. Other Apple apps, such as Keynote, are protected until you turn that off in Settings.
- **A second check.** Before each move, separate code confirms that the file is the app itself or lies directly in one of the folders below.

<details>
<summary>Folders that Oust searches</summary>

In `~/Library`: Application Support, Preferences (and ByHost), Caches, HTTPStorages, Containers, Group Containers, Saved Application State, Logs, WebKit, Cookies, Application Scripts and LaunchAgents. Also `/Library/Application Support`.

</details>

## Good to know

- **Permissions.** macOS may ask whether Oust may access data from other apps, which it needs to measure their containers, or manage other apps, which it needs to remove them.
- **Full Disk Access.** macOS keeps the containers of sandboxed apps behind this permission and never asks for it. Turn on Oust in System Settings → Privacy & Security → Full Disk Access, then reopen it. Without it, **Remove with Finder…** can move the containers. An update can make macOS stop accepting it while the switch still looks on. **Settings → Permissions** in Oust shows whether it really works. **Set Up…** clears the old entry and shows Oust in Finder, so you can drag it into the list again.
- **App Store apps**, and some that came with an installer, belong to the administrator. No permission for Oust changes that; **Remove with Finder…** lets Finder ask for your password. It uses the same Trash, but **Put Back** in Oust does not cover those files; use Finder's own.
- **The Trash still takes up space** until you empty it.
- **Privacy.** No account and no tracking. The only network request asks GitHub for the latest version, once a day; you can turn it off.

## Contributing

Found a bug, or a file that Oust missed? [Open an issue](https://github.com/dbarobin/oust/issues). To build Oust yourself, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Support

If Oust saves you some digging in the Library folder, you can [sponsor me on GitHub](https://github.com/sponsors/dbarobin) or [buy me a coffee on Ko-fi](https://ko-fi.com/robinwen).

## License

[MIT](LICENSE). Oust is inspired by [AppZapper](https://appzapper.com) and not affiliated with it.
